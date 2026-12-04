using System.Net.WebSockets;
using System.Text.Json;
using System.Threading.Channels;

internal sealed class PublicLobby(Accounts accounts)
{
    internal const int MaxConnections = 256;
    private const int MaxMessageBytes = 2048;
    private static readonly JsonSerializerOptions Json = new(JsonSerializerDefaults.Web);
    private readonly object gate = new();
    private readonly HashSet<Peer> peers = [];
    private readonly Dictionary<string, long> nextChat = new(StringComparer.Ordinal);
    private int online;

    private sealed record Command(string? Type, int Protocol, string? Token, string? Text);

    private sealed class Peer(WebSocket socket, CancellationToken cancellation) : IDisposable
    {
        internal WebSocket Socket { get; } = socket;
        internal CancellationTokenSource Stop { get; } = CancellationTokenSource.CreateLinkedTokenSource(cancellation);
        internal Channel<byte[]> Outbox { get; } = Channel.CreateBounded<byte[]>(new BoundedChannelOptions(32) { SingleReader = true });
        internal string? Username { get; set; }
        internal string? Session { get; set; }

        internal void Send(byte[] packet)
        {
            if (!Outbox.Writer.TryWrite(packet)) Stop.Cancel();
        }

        public void Dispose() => Stop.Dispose();
    }

    internal async Task Serve(WebSocket socket, string? cookie, CancellationToken cancellation)
    {
        using var peer = new Peer(socket, cancellation);
        var writer = Write(peer);
        var buffer = new byte[MaxMessageBytes];
        var joined = false;
        var rateWindow = Environment.TickCount64;
        var count = 0;
        try
        {
            while (socket.State == WebSocketState.Open)
            {
                using var limit = CancellationTokenSource.CreateLinkedTokenSource(peer.Stop.Token);
                limit.CancelAfter(TimeSpan.FromSeconds(joined ? 75 : 10));
                int size = 0;
                ValueWebSocketReceiveResult part;
                do
                {
                    if (size == buffer.Length) return;
                    part = await socket.ReceiveAsync(buffer.AsMemory(size), limit.Token);
                    if (part.MessageType != WebSocketMessageType.Text) return;
                    size += part.Count;
                } while (!part.EndOfMessage);
                if (Environment.TickCount64 - rateWindow >= 1000)
                {
                    rateWindow = Environment.TickCount64;
                    count = 0;
                }
                if (++count > 12) return;
                var command = JsonSerializer.Deserialize<Command>(buffer.AsSpan(0, size), Json);
                if (command is null) return;
                lock (gate)
                {
                    if (!joined)
                    {
                        if (command.Type != "hello" || command.Protocol != 1 || peers.Count >= MaxConnections) return;
                        peer.Session = string.IsNullOrEmpty(command.Token) ? cookie : command.Token;
                        peer.Username = accounts.Identify(peer.Session);
                        peers.Add(peer);
                        joined = true;
                        UpdatePresence(peer);
                    }
                    else if (peer.Username is not null && !SignedIn(peer))
                    {
                        // Reconnect as a guest if the login has expired or has been revoked.
                        return;
                    }
                    else if (command.Type == "chat" && peer.Username is { } name)
                    {
                        Post(peer, name, command.Text);
                    }
                }
            }
        }
        catch (Exception error) when (error is WebSocketException or OperationCanceledException or JsonException) { }
        finally
        {
            lock (gate)
            {
                if (peers.Remove(peer)) UpdatePresence();
            }
            peer.Outbox.Writer.TryComplete();
            peer.Stop.Cancel();
            await writer;
            if (socket.State is WebSocketState.Open or WebSocketState.CloseReceived)
            {
                using var limit = new CancellationTokenSource(TimeSpan.FromSeconds(1));
                try { await socket.CloseOutputAsync(WebSocketCloseStatus.NormalClosure, "Connection ended", limit.Token); }
                catch (Exception error) when (error is WebSocketException or OperationCanceledException) { }
            }
        }
    }

    private bool SignedIn(Peer peer) => peer.Username is { } name && accounts.Identify(peer.Session) == name;

    private void UpdatePresence(Peer? joined = null)
    {
        var count = peers.Count(p => p.Username is null) + peers.Select(p => p.Username).OfType<string>().Distinct().Count();
        if (joined is not null) Send(joined, new { type = "ready", online = count, username = joined.Username });
        if (online == count) return;
        online = count;
        var packet = JsonSerializer.SerializeToUtf8Bytes(new { type = "presence", online }, Json);
        foreach (var peer in peers)
            if (peer != joined) peer.Send(packet);
    }

    private void Post(Peer sender, string name, string? input)
    {
        if (ChatText.Normalize(input) is not { } text)
        {
            Send(sender, new { type = "chat_notice", message = ChatText.Invalid });
            return;
        }
        var now = Environment.TickCount64;
        if (nextChat.TryGetValue(name, out var next) && now < next)
        {
            Send(sender, new { type = "chat_notice", message = "Wait a moment before sending another message." });
            return;
        }
        if (nextChat.Count >= MaxConnections)
            foreach (var expired in nextChat.Where(entry => entry.Value <= now).Select(entry => entry.Key).ToArray()) nextChat.Remove(expired);
        nextChat[name] = now + 1500;
        var packet = JsonSerializer.SerializeToUtf8Bytes(new { type = "chat", username = name, text, own = false }, Json);
        foreach (var peer in peers)
            if (peer != sender && SignedIn(peer)) peer.Send(packet);
        Send(sender, new { type = "chat", username = name, text, own = true });
    }

    private static void Send<T>(Peer peer, T message) => peer.Send(JsonSerializer.SerializeToUtf8Bytes(message, Json));

    private static async Task Write(Peer peer)
    {
        try
        {
            await foreach (var packet in peer.Outbox.Reader.ReadAllAsync(peer.Stop.Token))
                await peer.Socket.SendAsync(packet.AsMemory(), WebSocketMessageType.Text, true, peer.Stop.Token);
        }
        catch (Exception error) when (error is WebSocketException or OperationCanceledException) { peer.Stop.Cancel(); }
    }
}
