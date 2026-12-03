using Microsoft.AspNetCore.Mvc;

internal static partial class Portal
{
    private sealed record SettingsInput(bool? DuelChat, bool? BattleSound);

    private static void MapPlayerSaves(WebApplication app, Accounts accounts, PlayerSaves saves)
    {
        app.MapGet("/api/player-settings", (HttpContext context) =>
            accounts.Identify(Token(context)) is { } name ? Results.Ok(saves.Settings(name)) : Error("Sign in first.", 401));
        app.MapPost("/api/player-settings", (HttpContext context, SettingsInput input) =>
        {
            if (!AccountRequest(context, app.Environment)) return Error("Open the official HTTPS site.", 403);
            if (accounts.Identify(Token(context)) is not { } name) return Error("Sign in first.", 401);
            if (input.DuelChat is not { } chat || input.BattleSound is not { } sound)
                return Error("Choose the chat and sound preferences.", 400);
            return Results.Ok(saves.SetSettings(name, new(chat, sound)));
        }).RequireRateLimiting("player-saves");
        app.MapGet("/api/player-decks", (HttpContext context) =>
            accounts.Identify(Token(context)) is { } name ? Results.Ok(saves.Decks(name)) : Error("Sign in first.", 401));
        app.MapPost("/api/player-decks", (HttpContext context, PlayerSaves.DeckChange input) =>
        {
            if (!AccountRequest(context, app.Environment)) return Error("Open the official HTTPS site.", 403);
            if (accounts.Identify(Token(context)) is not { } name) return Error("Sign in first.", 401);
            if (!PlayerSaves.ValidChange(input)) return Error("Choose a deck name, a starting location, and up to 60 cards.", 400);
            var (decks, error) = saves.ChangeDeck(name, input);
            return error is null ? Results.Ok(decks) : Error(error, 409);
        }).WithMetadata(new RequestSizeLimitAttribute(8192)).RequireRateLimiting("player-saves");
    }
}
