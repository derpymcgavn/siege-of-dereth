using System.Net.Mail;
using System.Security.Cryptography;
using System.Text;
using Microsoft.AspNetCore.Identity;

internal sealed partial class Accounts
{
    private sealed record Ticket(string Purpose, string Username, string PasswordHash, string? Email, DateTimeOffset Expires);
    internal sealed record RecoveryMail(string Address, string LinkPurpose, string Code);
    private readonly Dictionary<string, Ticket> tickets = new(StringComparer.Ordinal);

    private static string NewSecret() => Convert.ToHexString(RandomNumberGenerator.GetBytes(32));
    private static string HashSecret(string code) => Convert.ToHexString(SHA256.HashData(Encoding.ASCII.GetBytes(code)));

    internal static string? ValidEmail(string? email)
    {
        email = email?.Trim();
        return email is { Length: > 0 and <= 254 } &&
            MailAddress.TryCreate(email, out var address) && address.Address == email ? email : null;
    }

    internal bool HasRecoveryEmail(string? name)
    {
        lock (gate)
            return name is not null && profiles.TryGetValue(name, out var profile) && profile.Email is not null;
    }

    internal bool TryVerifyEmail(string name, string email, string password, out RecoveryMail? mail)
    {
        mail = null;
        Profile profile;
        lock (gate) profile = profiles[name];
        if (hasher.VerifyHashedPassword(profile, profile.PasswordHash, password) == PasswordVerificationResult.Failed) return false;
        lock (gate)
        {
            if (profiles[name].PasswordHash != profile.PasswordHash) return false;
            if (Issue("verify", profile, email, 30, 2) is { } code) mail = new(email, "verify", code);
            return true;
        }
    }

    internal RecoveryMail? RequestReset(string email)
    {
        lock (gate)
        {
            var profile = profiles.Values.FirstOrDefault(profile => Same(profile.Email, email));
            return profile is not null && Issue("reset", profile, profile.Email, 30, 2) is { } code
                ? new(profile.Email!, "reset", code) : null;
        }
    }

    internal bool ConfirmEmail(string code)
    {
        lock (gate)
        {
            if (Take("verify", code) is not { Email: { } email } ticket ||
                profiles.Values.Any(profile => !Same(profile.Name, ticket.Username) && Same(profile.Email, email))) return false;
            var profile = profiles[ticket.Username];
            var updated = new Dictionary<string, Profile>(profiles, profiles.Comparer) { [profile.Name] = profile with { Email = email } };
            Save(updated);
            RemoveTickets(profile.Name, "reset");
            return true;
        }
    }

    internal bool ResetPassword(string code, string password)
    {
        if (!ValidCredentials("reset", password)) return false;
        lock (gate)
        {
            if (Take("reset", code) is not { } ticket) return false;
            var profile = profiles[ticket.Username];
            if (!Same(profile.Email, ticket.Email)) return false;
            var updated = new Dictionary<string, Profile>(profiles, profiles.Comparer) {
                [profile.Name] = profile with { PasswordHash = hasher.HashPassword(profile, password) }
            };
            Save(updated);
            foreach (var login in logins.Where(pair => Same(pair.Value.Name, profile.Name)).Select(pair => pair.Key).ToArray())
                logins.Remove(login);
            RemoveTickets(profile.Name);
            return true;
        }
    }

    internal string? MakeGameCode(string name)
    {
        lock (gate) return Issue("game", profiles[name], null, 5, 0);
    }

    internal (string Name, string Token)? RedeemGameCode(string code)
    {
        lock (gate)
            return Take("game", code) is { } ticket && NewLogin(ticket.Username) is { } token ? (ticket.Username, token) : null;
    }

    private static bool Same(string? first, string? second) => string.Equals(first, second, StringComparison.OrdinalIgnoreCase);

    private string? Issue(string purpose, Profile profile, string? email, int minutes, int cooldown)
    {
        var now = DateTimeOffset.UtcNow;
        foreach (var expired in tickets.Where(pair => pair.Value.Expires <= now).Select(pair => pair.Key).ToArray())
            tickets.Remove(expired);
        if (tickets.Values.Any(ticket => Same(ticket.Username, profile.Name) && ticket.Purpose == purpose &&
            ticket.Expires.AddMinutes(cooldown - minutes) > now)) return null;
        RemoveTickets(profile.Name, purpose);
        if (tickets.Count >= 20_000) return null;
        var code = purpose == "game" ? Convert.ToHexString(RandomNumberGenerator.GetBytes(16)) : NewSecret();
        tickets.Add(HashSecret(code), new(purpose, profile.Name, profile.PasswordHash, email, now.AddMinutes(minutes)));
        return code;
    }

    private Ticket? Take(string purpose, string code)
    {
        if (code.Length != (purpose == "game" ? 32 : 64) || !code.All(Uri.IsHexDigit)) return null;
        var key = HashSecret(code.ToUpperInvariant());
        if (!tickets.TryGetValue(key, out var ticket) || ticket.Purpose != purpose) return null;
        tickets.Remove(key);
        return ticket.Expires > DateTimeOffset.UtcNow && profiles[ticket.Username].PasswordHash == ticket.PasswordHash
            ? ticket : null;
    }

    private void RemoveTickets(string name, string? purpose = null)
    {
        foreach (var key in tickets.Where(pair => Same(pair.Value.Username, name) &&
            (purpose is null || pair.Value.Purpose == purpose)).Select(pair => pair.Key).ToArray()) tickets.Remove(key);
    }
}
