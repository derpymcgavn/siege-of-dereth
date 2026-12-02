internal sealed partial class Accounts
{
    private sealed record Encounter(string Opponent, DateTimeOffset At);
    private sealed record Review(string From, int Stars, string Comment, DateTimeOffset At);
    private const int FeedbackDays = 30;

    private static Encounter[] Finished(Profile profile, string opponent, DateTimeOffset now) =>
        new[] { new Encounter(opponent, now) }.Concat((profile.RecentDuels ?? [])
            .Where(item => !Same(item.Opponent, opponent) && item.At > now.AddDays(-FeedbackDays)))
            .Take(50).ToArray();

    internal object Feedback(string name)
    {
        lock (gate)
        {
            var profile = profiles[name];
            var recent = (profile.RecentDuels ?? []).Where(item => item.At > DateTimeOffset.UtcNow.AddDays(-FeedbackDays));
            return new
            {
                Opponents = recent.Select(item => new {
                    Name = item.Opponent,
                    Reviewed = (profiles[item.Opponent].Reviews ?? []).Any(review => Same(review.From, name))
                }).ToArray(),
                Received = (profile.Reviews ?? []).Take(50).ToArray()
            };
        }
    }

    internal bool ReviewOpponent(string name, string opponent, int stars, string comment)
    {
        lock (gate)
        {
            var now = DateTimeOffset.UtcNow;
            var profile = profiles[name];
            if (Same(name, opponent) || !profiles.TryGetValue(opponent, out var recipient) ||
                !(profile.RecentDuels ?? []).Any(item => Same(item.Opponent, opponent) && item.At > now.AddDays(-FeedbackDays))) return false;
            var existing = recipient.Reviews ?? [];
            if (existing.Any(review => Same(review.From, name))) return false;
            var reviews = new[] { new Review(profile.Name, stars, comment, now) }.Concat(existing).ToArray();
            Save(new(profiles, profiles.Comparer) { [recipient.Name] = recipient with { Reviews = reviews } });
            return true;
        }
    }
}
