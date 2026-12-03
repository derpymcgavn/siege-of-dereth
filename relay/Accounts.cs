using System.Security.Cryptography;
using System.Text.Json;
using System.Text.RegularExpressions;
using Microsoft.AspNetCore.Identity;
using Microsoft.Extensions.Options;

internal sealed partial class Accounts
{
    private sealed record Profile(string Name, string PasswordHash, int Wins = 0, int Losses = 0,
        string? Email = null, Encounter[]? RecentDuels = null, Review[]? Reviews = null, FriendLink[]? FriendLinks = null);
    private sealed record Login(string Name, DateTimeOffset Expires);
    private readonly object gate = new();
    private readonly Dictionary<string, Login> logins = new(StringComparer.Ordinal);
    private readonly PasswordHasher<Profile> hasher = new(Options.Create(new PasswordHasherOptions { IterationCount = 210_000 }));
    private readonly Profile dummy;
    private readonly string path;
    private readonly string? admin;
    private Dictionary<string, Profile> profiles;

    internal Accounts(string directory)
    {
        Directory.CreateDirectory(directory);
        path = Path.Combine(directory, "scoreboard.json");
        profiles = new Dictionary<string, Profile>(StringComparer.OrdinalIgnoreCase);
        if (File.Exists(path))
        {
            var saved = JsonSerializer.Deserialize<Profile[]>(File.ReadAllBytes(path))
                ?? throw new InvalidDataException("The account database did not contain profiles.");
            foreach (var profile in saved) profiles.Add(profile.Name, profile);
        }
        var adminFile = Path.Combine(directory, "admin-account.txt");
        if (File.Exists(adminFile) && profiles.TryGetValue(File.ReadAllText(adminFile).Trim(), out var administrator))
            admin = administrator.Name;
        dummy = new Profile("", "");
        dummy = dummy with { PasswordHash = hasher.HashPassword(dummy, Convert.ToHexString(RandomNumberGenerator.GetBytes(32))) };
    }

    [GeneratedRegex(@"\A[A-Za-z0-9][A-Za-z0-9_-]{2,19}\z", RegexOptions.CultureInvariant)]
    private static partial Regex Usernames();

    internal static bool ValidCredentials(string? name, string? password) =>
        name is not null && name.Length <= 20 && Usernames().IsMatch(name) &&
        password is { Length: >= 12 and <= 128 };

    internal bool Register(string name, string password)
    {
        var profile = new Profile(name, "");
        profile = profile with { PasswordHash = hasher.HashPassword(profile, password) };
        lock (gate)
        {
            if (profiles.ContainsKey(name) || profiles.Count >= 10_000) return false;
            var updated = new Dictionary<string, Profile>(profiles, profiles.Comparer) { [name] = profile };
            Save(updated);
            return true;
        }
    }

    internal string? SignIn(string name, string password)
    {
        Profile? profile;
        lock (gate) profiles.TryGetValue(name, out profile);
        var candidate = profile ?? dummy;
        if (hasher.VerifyHashedPassword(candidate, candidate.PasswordHash, password) == PasswordVerificationResult.Failed ||
            profile is null) return null;
        lock (gate)
        {
            return profiles[profile.Name].PasswordHash == profile.PasswordHash ? NewLogin(profile.Name) : null;
        }
    }

    private string? NewLogin(string name)
    {
        var now = DateTimeOffset.UtcNow;
        foreach (var expired in logins.Where(pair => pair.Value.Expires <= now).Select(pair => pair.Key).ToArray())
            logins.Remove(expired);
        if (logins.Count >= 20_000) return null;
        var token = NewSecret();
        logins.Add(token, new Login(name, now.AddHours(12)));
        return token;
    }

    internal string? Identify(string? token)
    {
        if (token is not { Length: 64 }) return null;
        lock (gate)
            return logins.TryGetValue(token, out var login) && login.Expires > DateTimeOffset.UtcNow ? login.Name : null;
    }

    internal bool IsAdmin(string? authenticatedName) => authenticatedName is not null && authenticatedName == admin;

    internal void SignOut(string? token)
    {
        if (token is not { Length: 64 }) return;
        lock (gate) logins.Remove(token);
    }

    internal object Scoreboard()
    {
        lock (gate)
            return profiles.Values.Where(profile => profile.Wins + profile.Losses > 0)
                .OrderByDescending(profile => profile.Wins).ThenBy(profile => profile.Losses)
                .ThenBy(profile => profile.Name, StringComparer.OrdinalIgnoreCase).Take(100)
                .Select(profile => new { profile.Name, profile.Wins, profile.Losses,
                    Rating = profile.Reviews?.Length > 0 ? (double?)Math.Round(profile.Reviews.Average(r => r.Stars), 1) : null,
                    Ratings = profile.Reviews?.Length ?? 0 }).ToArray();
    }

    internal void Record(string winner, string loser)
    {
        lock (gate)
        {
            var first = profiles[winner];
            var second = profiles[loser];
            var now = DateTimeOffset.UtcNow;
            var updated = new Dictionary<string, Profile>(profiles, profiles.Comparer)
            {
                [winner] = first with { Wins = checked(first.Wins + 1), RecentDuels = Finished(first, loser, now) },
                [loser] = second with { Losses = checked(second.Losses + 1), RecentDuels = Finished(second, winner, now) }
            };
            Save(updated);
        }
    }

    private void Save(Dictionary<string, Profile> updated)
    {
        var pending = path + ".tmp";
        using (var file = new FileStream(pending, FileMode.Create, FileAccess.Write, FileShare.None))
        {
            JsonSerializer.Serialize(file, updated.Values.ToArray());
            file.Flush(flushToDisk: true);
        }
        File.Move(pending, path, overwrite: true);
        profiles = updated;
    }
}
