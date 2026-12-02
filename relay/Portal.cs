using System.Threading.RateLimiting;
using System.Text.RegularExpressions;
using Microsoft.AspNetCore.HttpOverrides;
using Microsoft.AspNetCore.RateLimiting;

internal static class Portal
{
    private const string Cookie = "__Host-Siege";
    private const string LocalCookie = "SiegeLocal";
    private sealed record Credentials(string? Username, string? Password, string? Client);

    internal static void Configure(WebApplicationBuilder builder)
    {
        builder.Services.Configure<ForwardedHeadersOptions>(options =>
        {
            options.ForwardedHeaders = ForwardedHeaders.XForwardedFor | ForwardedHeaders.XForwardedProto;
            options.ForwardLimit = 1;
        });
        builder.Services.AddRateLimiter(options =>
        {
            options.RejectionStatusCode = StatusCodes.Status429TooManyRequests;
            options.AddPolicy("account", context =>
                RateLimitPartition.GetFixedWindowLimiter(context.Connection.RemoteIpAddress?.ToString() ?? "local",
                    _ => new FixedWindowRateLimiterOptions { PermitLimit = 12, Window = TimeSpan.FromMinutes(1) }));
        });
    }

    internal static void Map(WebApplication app, Accounts accounts, DuelRooms rooms)
    {
        app.UseForwardedHeaders();
        app.UseRateLimiter();
        app.Use(async (context, next) =>
        {
            context.Response.Headers.XContentTypeOptions = "nosniff";
            context.Response.Headers.XFrameOptions = "DENY";
            context.Response.Headers["Referrer-Policy"] = "no-referrer";
            if (context.Request.Path.StartsWithSegments("/api"))
                context.Response.Headers.CacheControl = "no-store";
            await next();
        });

        var web = Path.Combine(AppContext.BaseDirectory, "wwwroot");
        IResult Page(string filename, string mime) => File.Exists(Path.Combine(web, filename))
            ? Results.File(Path.Combine(web, filename), mime)
            : Results.NotFound();
        app.MapGet("/", () => Page("index.html", "text/html; charset=utf-8"));
        app.MapGet("/site.css", () => Page("site.css", "text/css; charset=utf-8"));
        app.MapGet("/site.js", () => Page("site.js", "text/javascript; charset=utf-8"));
        app.MapGet("/card-back.png", () => Page("card-back.png", "image/png"));
        app.MapGet("/atlas", () => Page("atlas.html", "text/html; charset=utf-8"));
        app.MapGet("/api/atlas/art/{version}/{size}/{key}.webp",
            (string version, string size, string key, HttpContext context) =>
            {
                if (!Regex.IsMatch(version, @"\A[a-f0-9]{16}\z") ||
                    size is not ("thumb" or "detail") ||
                    !Regex.IsMatch(key, @"\A[A-Za-z0-9_]{1,100}\z"))
                    return Results.NotFound();

                var path = Path.Combine(web, "atlas-art", version, size, key + ".webp");
                if (!File.Exists(path)) return Results.NotFound();

                context.Response.Headers.CacheControl = "public, max-age=31536000, immutable";
                return Results.File(path, "image/webp", lastModified: File.GetLastWriteTimeUtc(path));
            });
        app.MapGet("/api/rooms", () => Results.Ok(rooms.List()));
        app.MapGet("/api/scoreboard", () => Results.Ok(accounts.Scoreboard()));
        app.MapGet("/api/me", (HttpContext context) => Results.Ok(new { username = accounts.Identify(Token(context)) }));
        app.MapPost("/api/register", (HttpContext context, Credentials input) =>
        {
            if (!AccountRequest(context, app.Environment)) return Error("Open the official HTTPS site.", 403);
            if (!Accounts.ValidCredentials(input.Username, input.Password))
                return Error("Use a 3–20 character username and a 12–128 character password.", 400);
            return accounts.Register(input.Username!, input.Password!)
                ? Results.Ok(new { username = input.Username })
                : Error("That username is unavailable.", 409);
        }).RequireRateLimiting("account");
        app.MapPost("/api/login", (HttpContext context, Credentials input) =>
        {
            if (!AccountRequest(context, app.Environment)) return Error("Open the official HTTPS site.", 403);
            if (!Accounts.ValidCredentials(input.Username, input.Password) ||
                accounts.SignIn(input.Username!, input.Password!) is not { } token)
                return Error("Username or password was not accepted.", 401);
            var username = accounts.Identify(token);
            if (input.Client == "game") return Results.Ok(new { username, token });
            accounts.SignOut(Token(context));
            context.Response.Cookies.Append(context.Request.IsHttps ? Cookie : LocalCookie, token, CookieOptions(context));
            return Results.Ok(new { username });
        }).RequireRateLimiting("account");
        app.MapPost("/api/logout", (HttpContext context) =>
        {
            if (!AccountRequest(context, app.Environment)) return Error("Open the official HTTPS site.", 403);
            accounts.SignOut(Token(context));
            context.Response.Cookies.Delete(context.Request.IsHttps ? Cookie : LocalCookie, CookieOptions(context));
            return Results.NoContent();
        });
    }

    private static IResult Error(string message, int status) => Results.Json(new { message }, statusCode: status);

    private static string? Token(HttpContext context)
    {
        var bearer = context.Request.Headers.Authorization.ToString();
        return bearer.StartsWith("Bearer ", StringComparison.Ordinal) ? bearer[7..]
            : context.Request.Cookies[context.Request.IsHttps ? Cookie : LocalCookie];
    }

    private static CookieOptions CookieOptions(HttpContext context) => new()
    {
        Secure = context.Request.IsHttps, HttpOnly = true, SameSite = SameSiteMode.Strict, Path = "/",
        MaxAge = TimeSpan.FromHours(12)
    };

    private static bool AccountRequest(HttpContext context, IHostEnvironment environment)
    {
        if (!context.Request.IsHttps &&
            !(environment.IsDevelopment() && context.Connection.RemoteIpAddress is { } ip && System.Net.IPAddress.IsLoopback(ip)))
            return false;
        var origin = context.Request.Headers.Origin.ToString();
        return origin.Length == 0 ||
            string.Equals(origin, $"{context.Request.Scheme}://{context.Request.Host}", StringComparison.OrdinalIgnoreCase);
    }
}
