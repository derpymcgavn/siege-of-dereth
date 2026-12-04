using System.Net.WebSockets;
using System.Security.Cryptography;
using System.Text.Json;
using System.Text.Json.Serialization;
using System.Threading.Channels;

var builder = WebApplication.CreateSlimBuilder(args);
var dataDirectory = builder.Configuration["siege_data"] ?? Path.Combine(AppContext.BaseDirectory, "data");
var accountConfig = Path.Combine(dataDirectory, "account-services.json");
if (File.Exists(accountConfig))
{
    var settings = JsonSerializer.Deserialize<Dictionary<string, string?>>(File.ReadAllBytes(accountConfig))
        ?? throw new InvalidDataException("The account services configuration is invalid.");
    builder.Configuration.AddInMemoryCollection(settings.Where(pair =>
        (pair.Key.StartsWith("siege_turnstile_", StringComparison.Ordinal) ||
            pair.Key.StartsWith("siege_smtp_", StringComparison.Ordinal)) && builder.Configuration[pair.Key] is null));
}
if (string.IsNullOrWhiteSpace(builder.Configuration["urls"]) &&
    string.IsNullOrWhiteSpace(builder.Configuration["http_ports"]) &&
    string.IsNullOrWhiteSpace(builder.Configuration["https_ports"]))
    builder.WebHost.UseUrls("http://127.0.0.1:8050");
builder.WebHost.ConfigureKestrel(options =>
{
    options.AddServerHeader = false;
    options.Limits.MaxConcurrentUpgradedConnections = 128 + PublicLobby.MaxConnections;
    options.Limits.MaxRequestBodySize = 4096;
});
Portal.Configure(builder);

var app = builder.Build();
var accounts = new Accounts(dataDirectory);
var saves = new PlayerSaves(dataDirectory);
var rooms = new DuelRooms(accounts, saves, app.Logger);
var lobby = new PublicLobby(accounts);
Portal.Map(app, accounts, rooms, saves);
app.UseWebSockets(new WebSocketOptions { KeepAliveInterval = TimeSpan.FromSeconds(20) });
app.MapGet("/health", () => Results.Ok(new { ready = true, relay = "siege-of-dereth", protocol = DuelRooms.Protocol }));
app.MapGet("/duel", async context =>
{
    if (!context.WebSockets.IsWebSocketRequest)
    {
        context.Response.StatusCode = StatusCodes.Status400BadRequest;
        return;
    }
    using var socket = await context.WebSockets.AcceptWebSocketAsync();
    await rooms.Serve(socket, Portal.DuelCookie(context, app.Environment), context.RequestAborted);
});
app.MapGet("/api/lobby", async context =>
{
    if (!Portal.AccountRequest(context, app.Environment))
    {
        context.Response.StatusCode = StatusCodes.Status403Forbidden;
        return;
    }
    if (!context.WebSockets.IsWebSocketRequest)
    {
        context.Response.StatusCode = StatusCodes.Status400BadRequest;
        return;
    }
    using var socket = await context.WebSockets.AcceptWebSocketAsync();
    await lobby.Serve(socket, Portal.DuelCookie(context, app.Environment), context.RequestAborted);
});
app.Run();

internal sealed class DuelRooms(Accounts accounts, PlayerSaves saves, ILogger logger)
{
    internal const int Protocol = 1;
    private const int MaxBytes = 65_536;
    private const int MaxRooms = 48;
    private const string Alphabet = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
    private readonly object gate = new();
    private readonly Dictionary<string, Room> rooms = new(StringComparer.Ordinal);

    private sealed class Room(string code, Player host, bool listed, string battlefield)
    {
        internal string Code { get; } = code;
        internal Player Host { get; } = host;
        internal Player? Guest { get; set; }
        internal bool Listed { get; } = listed;
        internal string Battlefield { get; } = battlefield;
        internal bool Recorded { get; set; }
        internal Player? Opponent(Player player) => player == Host ? Guest : Host;
    }

    private sealed class Player(WebSocket socket, string? cookie, CancellationToken cancellation) : IDisposable
    {
        internal WebSocket Socket { get; } = socket;
        internal string? Cookie { get; } = cookie;
        internal CancellationTokenSource Stop { get; } = CancellationTokenSource.CreateLinkedTokenSource(cancellation);
        internal Channel<Packet> Outbox { get; } = Channel.CreateBounded<Packet>(
            new BoundedChannelOptions(24) { SingleReader = true });
        internal Room? Room { get; set; }
        internal string? Username { get; set; }
        internal string? Session { get; set; }
        internal int? ReportedWinner { get; set; }
        internal bool SupportsChat { get; set; }
        internal long NextChatAt { get; set; }

        internal void Send(Packet packet)
        {
            if (!Outbox.Writer.TryWrite(packet)) Stop.Cancel();
        }

        public void Dispose() => Stop.Dispose();
    }

    private sealed record Packet(WebSocketMessageType Kind, byte[] Data);
    private sealed record Command(
        [property: JsonPropertyName("type")] string? Type,
        [property: JsonPropertyName("code")] string? Code,
        [property: JsonPropertyName("protocol")] int Protocol,
        [property: JsonPropertyName("token")] string? Token,
        [property: JsonPropertyName("listed")] bool Listed,
        [property: JsonPropertyName("battlefield")] string? Battlefield,
        [property: JsonPropertyName("winner")] int? Winner,
        [property: JsonPropertyName("chat")] bool Chat,
        [property: JsonPropertyName("text")] string? Text);

    internal object List()
    {
        lock (gate)
            return rooms.Values.Where(room => room.Listed && room.Guest is null)
                .Select(room => new { room.Code, host = room.Host.Username ?? "Guest", room.Battlefield }).ToArray();
    }

    internal async Task Serve(WebSocket socket, string? cookie, CancellationToken cancellation)
    {
        using var player = new Player(socket, cookie, cancellation);
        var writer = Write(player);
        var buffer = new byte[MaxBytes];
        long rateWindow = Environment.TickCount64;
        int count = 0;
        try
        {
            while (socket.State == WebSocketState.Open)
            {
                using var limit = CancellationTokenSource.CreateLinkedTokenSource(player.Stop.Token);
                limit.CancelAfter(TimeSpan.FromSeconds(player.Room is null ? 10 : 75));
                int size = 0;
                WebSocketReceiveResult part;
                do
                {
                    if (size == buffer.Length) return;
                    part = await socket.ReceiveAsync(new ArraySegment<byte>(buffer, size, buffer.Length - size), limit.Token);
                    if (part.MessageType == WebSocketMessageType.Close) return;
                    size += part.Count;
                } while (!part.EndOfMessage);

                if (Environment.TickCount64 - rateWindow >= 1000)
                {
                    count = 0;
                    rateWindow = Environment.TickCount64;
                }
                if (++count > 40) return;

                if (part.MessageType == WebSocketMessageType.Text)
                {
                    if (size > 2048) return;
                    var command = JsonSerializer.Deserialize<Command>(buffer.AsSpan(0, size));
                    if (command is null || (size > 512 && command.Type != "chat")) return;
                    lock (gate) Handle(player, command);
                }
                else if (size > 0)
                {
                    lock (gate)
                        player.Room?.Opponent(player)?.Send(new Packet(WebSocketMessageType.Binary, buffer[..size]));
                }
            }
        }
        catch (Exception error) when (error is WebSocketException or OperationCanceledException or JsonException) { }
        finally
        {
            lock (gate) Leave(player);
            player.Outbox.Writer.TryComplete();
            player.Stop.Cancel();
            await writer;
            if (socket.State is WebSocketState.Open or WebSocketState.CloseReceived)
            {
                using var limit = new CancellationTokenSource(TimeSpan.FromSeconds(1));
                try { await socket.CloseOutputAsync(WebSocketCloseStatus.NormalClosure, "Connection ended", limit.Token); }
                catch (Exception error) when (error is WebSocketException or OperationCanceledException) { }
            }
        }
    }

    private static async Task Write(Player player)
    {
        try
        {
            await foreach (var packet in player.Outbox.Reader.ReadAllAsync(player.Stop.Token))
                await player.Socket.SendAsync(packet.Data.AsMemory(), packet.Kind, true, player.Stop.Token);
        }
        catch (Exception error) when (error is WebSocketException or OperationCanceledException)
        {
            player.Stop.Cancel();
        }
    }

    private void Handle(Player player, Command command)
    {
        if (player.Room is not null)
        {
            if (command.Type == "ping") Send(player, new { type = "pong" });
            if (command.Type == "result" && command.Winner is 0 or 1)
                RecordResult(player.Room, player, command.Winner.Value);
            if (command.Type == "chat" && player.SupportsChat && player.Room.Opponent(player) is { SupportsChat: true } opponent)
            {
                if (IsSignedIn(player) && IsSignedIn(opponent)) ForwardChat(player, opponent, command.Text);
                else
                {
                    player.SupportsChat = opponent.SupportsChat = false;
                    Send(player, new { type = "chat_closed" });
                    Send(opponent, new { type = "chat_closed" });
                }
            }
            return;
        }
        if (command.Protocol != Protocol)
        {
            Send(player, new { type = "error", message = "This relay needs a compatible game version." });
            return;
        }
        player.Session = string.IsNullOrEmpty(command.Token) ? player.Cookie : command.Token;
        player.Username = accounts.Identify(player.Session);
        player.SupportsChat = command.Chat && player.Username is { } name && saves.Settings(name).DuelChat;
        if (!string.IsNullOrEmpty(command.Token) && player.Username is null)
        {
            Send(player, new { type = "error", message = "Your sign-in expired. Sign in again or play as a guest." });
            return;
        }
        if (command.Type == "host")
        {
            if (rooms.Count >= MaxRooms)
            {
                Send(player, new { type = "error", message = "The relay is full. Try again shortly." });
                return;
            }
            string code;
            do
            {
                code = string.Create(8, Alphabet, (chars, alphabet) =>
                {
                    for (var i = 0; i < chars.Length; ++i)
                        chars[i] = alphabet[RandomNumberGenerator.GetInt32(alphabet.Length)];
                });
            } while (rooms.ContainsKey(code));
            var field = command.Battlefield is { Length: > 0 and <= 40 } site &&
                site.All(letter => char.IsAsciiLetterLower(letter) || letter == '_') ? site : "obsidian_span";
            var room = new Room(code, player, command.Listed, field);
            rooms.Add(code, room);
            player.Room = room;
            Send(player, new { type = "room", code });
        }
        else if (command.Type == "join")
        {
            string code = (command.Code ?? "").Trim().ToUpperInvariant();
            if (!rooms.TryGetValue(code, out var room))
            {
                Send(player, new { type = "error", message = "This invite expired or the room was not found." });
                return;
            }
            if (room.Guest is not null)
            {
                Send(player, new { type = "error", message = "This duel already has two players." });
                return;
            }
            room.Guest = player;
            player.Room = room;
            Send(player, new { type = "room", code });
            if (room.Host.SupportsChat && player.SupportsChat && IsSignedIn(room.Host))
            {
                Send(room.Host, new { type = "chat_ready" });
                Send(player, new { type = "chat_ready" });
            }
        }
    }

    private bool IsSignedIn(Player player) => player.Username is { } name && accounts.Identify(player.Session) == name;

    private static void ForwardChat(Player sender, Player opponent, string? input)
    {
        if (ChatText.Normalize(input) is not { } text)
        {
            Send(sender, new { type = "chat_notice", message = ChatText.Invalid });
            return;
        }
        var now = Environment.TickCount64;
        if (now < sender.NextChatAt)
        {
            Send(sender, new { type = "chat_notice", message = "Wait a moment before sending another message." });
            return;
        }
        sender.NextChatAt = now + 1000;
        Send(opponent, new { type = "chat", text, own = false });
        Send(sender, new { type = "chat", text, own = true });
    }

    private void RecordResult(Room room, Player player, int winner)
    {
        if (room.Recorded || player.ReportedWinner is not null ||
            room.Host.Username is not { } host || room.Guest?.Username is not { } guest ||
            string.Equals(host, guest, StringComparison.OrdinalIgnoreCase) || accounts.Identify(room.Host.Session) != host ||
            accounts.Identify(room.Guest.Session) != guest) return;
        player.ReportedWinner = winner;
        if (room.Host.ReportedWinner != winner || room.Guest.ReportedWinner != winner) return;
        try
        {
            accounts.Record(winner == 0 ? host : guest, winner == 0 ? guest : host);
            room.Recorded = true;
        }
        catch (IOException error) { logger.LogError(error, "A result could not be saved."); }
        catch (UnauthorizedAccessException error) { logger.LogError(error, "The scoreboard folder is not writable."); }
    }

    private void Leave(Player player)
    {
        if (player.Room is not { } room) return;
        rooms.Remove(room.Code);
        player.Room = null;
        if (room.Opponent(player) is not { } opponent) return;
        opponent.Room = null;
        Send(opponent, new { type = "closed", message = "The other player left the online duel." });
    }

    private static void Send<T>(Player player, T message) =>
        player.Send(new Packet(WebSocketMessageType.Text, JsonSerializer.SerializeToUtf8Bytes(message)));
}
