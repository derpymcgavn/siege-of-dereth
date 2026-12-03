internal sealed partial class Accounts
{
    private enum FriendState { Incoming, Outgoing, Accepted }
    private sealed record FriendLink(string Name, FriendState State);
    private const int MaxFriendLinks = 60;
    private const int MaxOutgoingRequests = 15;

    internal object Friends(string name)
    {
        lock (gate)
        {
            var links = (profiles[name].FriendLinks ?? []).OrderBy(link => link.Name, StringComparer.OrdinalIgnoreCase);
            return new
            {
                incoming = links.Where(link => link.State == FriendState.Incoming).Select(link => link.Name).ToArray(),
                friends = links.Where(link => link.State == FriendState.Accepted).Select(link => link.Name).ToArray(),
                outgoing = links.Where(link => link.State == FriendState.Outgoing).Select(link => link.Name).ToArray()
            };
        }
    }

    internal string? ChangeFriend(string name, string otherName, string action)
    {
        if (!Usernames().IsMatch(otherName) || Same(name, otherName)) return "Enter another player's username.";
        lock (gate)
        {
            if (!profiles.TryGetValue(otherName, out var other)) return "Player not found.";
            var own = profiles[name];
            var links = own.FriendLinks ?? [];
            var otherLinks = other.FriendLinks ?? [];
            var existing = links.FirstOrDefault(link => Same(link.Name, other.Name));
            switch (action)
            {
                case "request":
                    if (existing?.State is FriendState.Outgoing or FriendState.Accepted) return null;
                    if (existing is not null) return "This player already sent you a request. Accept it from your list.";
                    if (links.Length >= MaxFriendLinks || links.Count(link => link.State == FriendState.Outgoing) >= MaxOutgoingRequests)
                        return "Your friends list or sent requests are full.";
                    if (otherLinks.Length >= MaxFriendLinks) return "This player cannot receive more requests.";
                    links = [..links, new(other.Name, FriendState.Outgoing)];
                    otherLinks = [..otherLinks, new(own.Name, FriendState.Incoming)];
                    break;
                case "accept":
                    if (existing?.State == FriendState.Accepted) return null;
                    if (existing?.State != FriendState.Incoming) return "This request is no longer waiting for you.";
                    links = links.Select(link => Same(link.Name, other.Name) ? link with { State = FriendState.Accepted } : link).ToArray();
                    otherLinks = otherLinks.Select(link => Same(link.Name, own.Name) ? link with { State = FriendState.Accepted } : link).ToArray();
                    break;
                case "remove":
                    if (existing is null) return null;
                    links = links.Where(link => !Same(link.Name, other.Name)).ToArray();
                    otherLinks = otherLinks.Where(link => !Same(link.Name, own.Name)).ToArray();
                    break;
                default:
                    return "Unknown friends action.";
            }
            Save(new(profiles, profiles.Comparer)
            {
                [own.Name] = own with { FriendLinks = links },
                [other.Name] = other with { FriendLinks = otherLinks }
            });
            return null;
        }
    }
}
