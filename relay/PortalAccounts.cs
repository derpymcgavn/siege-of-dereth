internal static partial class Portal
{
    private sealed record EmailRequest(string? Email, string? Password, string? Captcha);
    private sealed record CodeRequest(string? Code, string? Password);
    private sealed record ReviewRequest(string? Opponent, int Stars, string? Comment);
    private sealed record FriendRequest(string? Username, string? Action);

    private static IResult CaptchaError() => Error("Complete the CAPTCHA and try again.", 403);

    private static void MapAccountFeatures(WebApplication app, Accounts accounts, AccountSecurity security)
    {
        app.MapGet("/api/account-options", () => Results.Ok(new {
            captchaRequired = security.CaptchaRequired, captchaSiteKey = security.CaptchaSiteKey,
            recoveryEnabled = security.RecoveryEnabled
        }));
        app.MapPost("/api/recovery/email", (HttpContext context, EmailRequest input) =>
        {
            if (!AccountRequest(context, app.Environment)) return Error("Open the official HTTPS site.", 403);
            if (!security.RecoveryEnabled) return Error("Email recovery is unavailable.", 503);
            if (accounts.Identify(Token(context)) is not { } name) return Error("Sign in first.", 401);
            if (Accounts.ValidEmail(input.Email) is not { } email) return Error("Enter a valid email address.", 400);
            if (input.Password is not { Length: >= 12 and <= 128 } password ||
                !accounts.TryVerifyEmail(name, email, password, out var mail)) return Error("The current password was not accepted.", 401);
            if (!security.QueueMail(mail)) return Error("Email is busy. Try again in a few minutes.", 503);
            return Results.Accepted();
        }).RequireRateLimiting("account");
        app.MapPost("/api/recovery/forgot", async (HttpContext context, EmailRequest input) =>
        {
            if (!AccountRequest(context, app.Environment)) return Error("Open the official HTTPS site.", 403);
            if (!security.RecoveryEnabled) return Error("Email recovery is unavailable.", 503);
            if (!await security.ValidateCaptcha(input.Captcha, "account", context)) return CaptchaError();
            if (Accounts.ValidEmail(input.Email) is { } email) security.QueueMail(accounts.RequestReset(email));
            return Results.Accepted();
        }).RequireRateLimiting("account");
        app.MapPost("/api/recovery/verify", (HttpContext context, CodeRequest input) =>
        {
            if (!AccountRequest(context, app.Environment)) return Error("Open the official HTTPS site.", 403);
            return accounts.ConfirmEmail(input.Code ?? "") ? Results.NoContent() : Error("This link is invalid or expired.", 400);
        }).RequireRateLimiting("account");
        app.MapPost("/api/recovery/reset", (HttpContext context, CodeRequest input) =>
        {
            if (!AccountRequest(context, app.Environment)) return Error("Open the official HTTPS site.", 403);
            if (input.Password is not { Length: >= 12 and <= 128 } password) return Error("Use a 12–128 character password.", 400);
            if (!accounts.ResetPassword(input.Code ?? "", password)) return Error("This link is invalid or expired.", 400);
            context.Response.Cookies.Delete(context.Request.IsHttps ? Cookie : LocalCookie, CookieOptions(context));
            return Results.NoContent();
        }).RequireRateLimiting("account");
        app.MapPost("/api/game-code", (HttpContext context) =>
        {
            if (!AccountRequest(context, app.Environment)) return Error("Open the official HTTPS site.", 403);
            if (accounts.Identify(SessionCookie(context)) is not { } name) return Error("Sign in on the website first.", 401);
            return accounts.MakeGameCode(name) is { } code ? Results.Ok(new { code }) : Error("Try again shortly.", 503);
        }).RequireRateLimiting("account");
        app.MapPost("/api/game-code/redeem", (HttpContext context, CodeRequest input) =>
        {
            if (!AccountRequest(context, app.Environment)) return Error("Open the official HTTPS site.", 403);
            return accounts.RedeemGameCode(input.Code ?? "") is { } game
                ? Results.Ok(new { username = game.Name, token = game.Token, admin = accounts.IsAdmin(game.Name) })
                : Error("This code is invalid, expired, or already used.", 401);
        }).RequireRateLimiting("account");
        app.MapGet("/api/feedback", (HttpContext context) =>
            accounts.Identify(Token(context)) is { } name ? Results.Ok(accounts.Feedback(name)) : Error("Sign in first.", 401));
        app.MapGet("/api/friends", (HttpContext context) =>
            accounts.Identify(Token(context)) is { } name ? Results.Ok(accounts.Friends(name)) : Error("Sign in first.", 401));
        app.MapPost("/api/friends", (HttpContext context, FriendRequest input) =>
        {
            if (!AccountRequest(context, app.Environment)) return Error("Open the official HTTPS site.", 403);
            if (accounts.Identify(Token(context)) is not { } name) return Error("Sign in first.", 401);
            var other = (input.Username ?? "").Trim();
            if (other.Length is < 3 or > 20 || input.Action is not ("request" or "accept" or "remove"))
                return Error("Enter a username and a valid friends action.", 400);
            var error = accounts.ChangeFriend(name, other, input.Action);
            return error is null ? Results.Ok(accounts.Friends(name)) : Error(error, 409);
        }).RequireRateLimiting("friends");
        app.MapPost("/api/feedback", (HttpContext context, ReviewRequest input) =>
        {
            if (!AccountRequest(context, app.Environment)) return Error("Open the official HTTPS site.", 403);
            if (accounts.Identify(Token(context)) is not { } name) return Error("Sign in first.", 401);
            var comment = (input.Comment ?? "").Trim();
            if (input.Opponent is not { Length: >= 3 and <= 20 } opponent || input.Stars is < 1 or > 5 ||
                comment.Length > 240 || comment.Any(c => char.IsControl(c) && c is not ('\n' or '\r')))
                return Error("Choose a recent opponent, 1–5 stars, and up to 240 characters.", 400);
            return accounts.ReviewOpponent(name, opponent, input.Stars, comment)
                ? Results.NoContent() : Error("You can review a recent opponent once, after a confirmed duel.", 409);
        }).RequireRateLimiting("feedback");
    }
}
