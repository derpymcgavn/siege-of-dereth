using System.Text;
using System.Text.Json;

internal sealed class PlayerSaves(string dataDirectory)
{
    internal sealed record Preferences(bool DuelChat = true, bool BattleSound = true);
    internal sealed record DeckInput(string? Name, string? Home, string[]? Cards);
    internal sealed record SavedDeck(Guid Id, int Revision, string Name, string Home, string[] Cards);
    internal sealed record DeckChange(string? Action, Guid? Id, int? Revision, DeckInput? Deck);
    private sealed record SaveData(Preferences Settings, SavedDeck[] Decks);

    private const int MaxDecks = 24;
    private static readonly JsonSerializerOptions Json = new(JsonSerializerDefaults.Web);
    private readonly object gate = new();
    private readonly string directory = Path.Combine(dataDirectory, "players");

    internal Preferences Settings(string player)
    {
        lock (gate) return Read(player).Settings;
    }

    internal Preferences SetSettings(string player, Preferences settings)
    {
        lock (gate)
        {
            var saved = Read(player);
            if (saved.Settings != settings) Write(player, saved with { Settings = settings });
            return settings;
        }
    }

    internal SavedDeck[] Decks(string player)
    {
        lock (gate) return Read(player).Decks;
    }

    private static bool CardKey(string? key) => key is { Length: > 0 and <= 80 } &&
        key.All(c => char.IsAsciiLetterLower(c) || char.IsAsciiDigit(c) || c is '_' or '-');

    internal static bool ValidChange(DeckChange change)
    {
        if (change.Action is "update" or "remove" && (change.Id is null || change.Revision is null or < 1)) return false;
        if (change.Action == "remove") return true;
        if (change.Action is not ("add" or "update") || change.Deck is not { } deck) return false;
        var name = deck.Name?.Trim();
        return !string.IsNullOrEmpty(name) && name.EnumerateRunes().Count() <= 36 &&
            !name.Any(c => char.IsControl(c) || c is '\u2028' or '\u2029') &&
            CardKey(deck.Home) && deck.Cards is { Length: <= 60 } cards && cards.All(CardKey);
    }

    internal (SavedDeck[]? Decks, string? Error) ChangeDeck(string player, DeckChange change)
    {
        lock (gate)
        {
            var saved = Read(player);
            var decks = saved.Decks.ToList();
            var index = decks.FindIndex(deck => deck.Id == change.Id);
            if (change.Action != "add" && (index < 0 || decks[index].Revision != change.Revision))
                return (null, "This deck changed on another device. Refresh the list and try again.");

            if (change.Action == "remove")
            {
                decks.RemoveAt(index);
            }
            else
            {
                var input = change.Deck!;
                var name = input.Name!.Trim();
                var duplicate = decks.FindIndex(deck => string.Equals(deck.Name, name, StringComparison.OrdinalIgnoreCase));
                if (duplicate >= 0 && (change.Action == "add" || duplicate != index))
                    return (null, "That name is already saved. Select the existing deck to update it, or rename your current deck.");
                if (change.Action == "add")
                {
                    if (decks.Count >= MaxDecks) return (null, "Your account deck library is full.");
                    decks.Add(new(Guid.NewGuid(), 1, name, input.Home!, input.Cards!));
                }
                else
                {
                    var prior = decks[index];
                    decks[index] = prior with { Revision = prior.Revision + 1, Name = name, Home = input.Home!, Cards = input.Cards! };
                }
            }

            var updated = decks.ToArray();
            Write(player, saved with { Decks = updated });
            return (updated, null);
        }
    }

    private string PathFor(string player) => Path.Combine(directory, $"player-{player.ToLowerInvariant()}.json");

    private SaveData Read(string player)
    {
        var path = PathFor(player);
        if (!File.Exists(path)) return new(new(), []);
        return JsonSerializer.Deserialize<SaveData>(File.ReadAllBytes(path), Json)
            ?? throw new InvalidDataException("The player save is empty.");
    }

    private void Write(string player, SaveData data)
    {
        Directory.CreateDirectory(directory);
        var path = PathFor(player);
        var pending = path + ".tmp";
        using (var file = new FileStream(pending, FileMode.Create, FileAccess.Write, FileShare.None))
        {
            JsonSerializer.Serialize(file, data, Json);
            file.Flush(flushToDisk: true);
        }
        File.Move(pending, path, overwrite: true);
    }
}
