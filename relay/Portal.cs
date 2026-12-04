using System.Threading.RateLimiting;
using System.Text.RegularExpressions;
using Microsoft.AspNetCore.HttpOverrides;
using Microsoft.AspNetCore.RateLimiting;

internal static partial class Portal
{
    private const string Cookie = "__Host-Siege";
    private const string LocalCookie = "SiegeLocal";
    private sealed record Credentials(string? Username, string? Password, string? Client, string? Captcha);
    private static readonly Dictionary<string, string> WebGameFiles = new(StringComparer.Ordinal)
    {
        ["index.html"] = "text/html; charset=utf-8",
        ["index.js"] = "text/javascript; charset=utf-8",
        ["index.audio.worklet.js"] = "text/javascript; charset=utf-8",
        ["index.audio.position.worklet.js"] = "text/javascript; charset=utf-8",
        ["index.wasm"] = "application/wasm",
        ["index.pck"] = "application/octet-stream",
        ["native-art.pck"] = "application/octet-stream",
        ["native-art.js"] = "text/javascript; charset=utf-8",
        ["boot-cache.js"] = "text/javascript; charset=utf-8",
        ["cache-worker.js"] = "text/javascript; charset=utf-8",
        ["index.png"] = "image/png",
        ["index.icon.png"] = "image/png",
        ["index.apple-touch-icon.png"] = "image/png",
    };

    internal static void Configure(WebApplicationBuilder builder)
    {
        builder.Services.AddSingleton<AccountSecurity>();
        builder.Services.AddHostedService(services => services.GetRequiredService<AccountSecurity>());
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
            options.AddPolicy("feedback", context =>
                RateLimitPartition.GetFixedWindowLimiter(context.Connection.RemoteIpAddress?.ToString() ?? "local",
                    _ => new FixedWindowRateLimiterOptions { PermitLimit = 12, Window = TimeSpan.FromMinutes(1) }));
            options.AddPolicy("friends", context =>
                RateLimitPartition.GetFixedWindowLimiter(context.Connection.RemoteIpAddress?.ToString() ?? "local",
                    _ => new FixedWindowRateLimiterOptions { PermitLimit = 20, Window = TimeSpan.FromMinutes(1) }));
            options.AddPolicy("player-saves", context =>
                RateLimitPartition.GetFixedWindowLimiter(context.Connection.RemoteIpAddress?.ToString() ?? "local",
                    _ => new FixedWindowRateLimiterOptions { PermitLimit = 30, Window = TimeSpan.FromMinutes(1) }));
        });
    }

    internal static void Map(WebApplication app, Accounts accounts, DuelRooms rooms, PlayerSaves saves)
    {
        var security = app.Services.GetRequiredService<AccountSecurity>();
        app.UseForwardedHeaders();
        app.UseRateLimiter();
        app.Use(async (context, next) =>
        {
            context.Response.Headers.XContentTypeOptions = "nosniff";
            context.Response.Headers.XFrameOptions = "DENY";
            context.Response.Headers["Referrer-Policy"] = "no-referrer";
            if (context.Request.Path == "/")
                context.Response.Headers.ContentSecurityPolicy =
                    "default-src 'self'; script-src 'self' https://challenges.cloudflare.com; " +
                    "frame-src https://challenges.cloudflare.com; connect-src 'self' https://challenges.cloudflare.com; " +
                    "img-src 'self' data:; style-src 'self'; base-uri 'self'; form-action 'self'; object-src 'none'";
            if (context.Request.Path.StartsWithSegments("/api"))
                context.Response.Headers.CacheControl = "no-store";
            await next();
        });

        var web = Path.Combine(AppContext.BaseDirectory, "wwwroot");
        var versionFile = Path.Combine(web, "play", "build-version.txt");
        var buildVersion = File.Exists(versionFile) ? File.ReadAllText(versionFile).Trim() : "";
        if (!Regex.IsMatch(buildVersion, @"\A[a-f0-9]{20}\z")) buildVersion = "";
        IResult Page(string filename, string mime) => File.Exists(Path.Combine(web, filename))
            ? Results.File(Path.Combine(web, filename), mime)
            : Results.NotFound();
        app.MapGet("/", () => Page("index.html", "text/html; charset=utf-8"));
        app.MapGet("/site.css", () => Page("site.css", "text/css; charset=utf-8"));
        app.MapGet("/site.js", () => Page("site.js", "text/javascript; charset=utf-8"));
        app.MapGet("/card-back.png", () => Page("card-back.png", "image/png"));
        app.MapGet("/atlas", () => Page("atlas.html", "text/html; charset=utf-8"));
        app.MapGet("/play", (HttpContext context) =>
        {
            if (!File.Exists(Path.Combine(web, "play", "index.html"))) return Results.NotFound();
            if (!(context.Request.Path.Value ?? "").EndsWith('/')) return Results.Redirect("/play/");
            return WebGameFile(web, "index.html", context);
        });
        app.MapGet("/play/{file}", (string file, HttpContext context) => WebGameFile(web, file, context));
        app.MapGet("/play/build/{version}/{file}", (string version, string file, HttpContext context) =>
            version == buildVersion && file is not ("index.html" or "cache-worker.js")
                ? WebGameFile(web, file, context, immutable: true) : Results.NotFound());
        app.MapGet("/api/play", () => Results.Ok(new
        {
            ready = File.Exists(Path.Combine(web, "play", "index.html")) && File.Exists(Path.Combine(web, "play", "index.pck")),
            version = buildVersion
        }));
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
        app.MapGet("/api/me", (HttpContext context) =>
        {
            var username = accounts.Identify(Token(context));
            return Results.Ok(new { username, admin = accounts.IsAdmin(username), recoveryEmailVerified = accounts.HasRecoveryEmail(username) });
        });
        app.MapPost("/api/register", async (HttpContext context, Credentials input) =>
        {
            if (!AccountRequest(context, app.Environment)) return Error("Open the official HTTPS site.", 403);
            if (!Accounts.ValidCredentials(input.Username, input.Password))
                return Error("Use a 3–20 character username and a 12–128 character password.", 400);
            if (!await security.ValidateCaptcha(input.Captcha, "account", context)) return CaptchaError();
            if (!accounts.Register(input.Username!, input.Password!)) return Error("That username is unavailable.", 409);
            if (input.Client == "web" && accounts.SignIn(input.Username!, input.Password!) is { } token)
                SetBrowserSession(context, accounts, token);
            return Results.Ok(new { username = input.Username });
        }).RequireRateLimiting("account");
        app.MapPost("/api/login", async (HttpContext context, Credentials input) =>
        {
            if (!AccountRequest(context, app.Environment)) return Error("Open the official HTTPS site.", 403);
            if (!await security.ValidateCaptcha(input.Captcha, "account", context)) return CaptchaError();
            if (!Accounts.ValidCredentials(input.Username, input.Password) ||
                accounts.SignIn(input.Username!, input.Password!) is not { } token)
                return Error("Username or password was not accepted.", 401);
            var username = accounts.Identify(token);
            if (input.Client == "game") return Results.Ok(new { username, token, admin = accounts.IsAdmin(username) });
            SetBrowserSession(context, accounts, token);
            return Results.Ok(new { username });
        }).RequireRateLimiting("account");
        app.MapPost("/api/logout", (HttpContext context) =>
        {
            if (!AccountRequest(context, app.Environment)) return Error("Open the official HTTPS site.", 403);
            accounts.SignOut(Token(context));
            context.Response.Cookies.Delete(context.Request.IsHttps ? Cookie : LocalCookie, CookieOptions(context));
            return Results.NoContent();
        });
        MapAccountFeatures(app, accounts, security);
        MapPlayerSaves(app, accounts, saves);
    }

    private static void SetBrowserSession(HttpContext context, Accounts accounts, string token)
    {
        accounts.SignOut(SessionCookie(context));
        context.Response.Cookies.Append(context.Request.IsHttps ? Cookie : LocalCookie, token, CookieOptions(context));
    }

    private static IResult WebGameFile(string web, string file, HttpContext context, bool immutable = false)
    {
        if (!WebGameFiles.TryGetValue(file, out var mime)) return Results.NotFound();
        var path = Path.Combine(web, "play", file);
        if (!File.Exists(path)) return Results.NotFound();
        context.Response.Headers.CacheControl = immutable ? "public, max-age=31536000, immutable" : "no-cache";
        if (file is "index.pck" or "index.wasm")
        {
            context.Response.Headers.Vary = "Accept-Encoding";
            var encodings = context.Request.GetTypedHeaders().AcceptEncoding;
            if (File.Exists(path + ".gz") && encodings.Any(value => value.Value == "gzip" && value.Quality != 0))
            {
                context.Response.Headers.ContentEncoding = "gzip";
                path += ".gz";
            }
        }
        return Results.File(path, mime, lastModified: File.GetLastWriteTimeUtc(path), enableRangeProcessing: true);
    }

    private static IResult Error(string message, int status) => Results.Json(new { message }, statusCode: status);

    private static string? Token(HttpContext context)
    {
        var bearer = context.Request.Headers.Authorization.ToString();
        return bearer.StartsWith("Bearer ", StringComparison.Ordinal) ? bearer[7..]
            : SessionCookie(context);
    }

    private static string? SessionCookie(HttpContext context) =>
        context.Request.Cookies[context.Request.IsHttps ? Cookie : LocalCookie];

    internal static string? DuelCookie(HttpContext context, IHostEnvironment environment) =>
        context.Request.Headers.Origin.Count == 1 && AccountRequest(context, environment)
            ? SessionCookie(context)
            : null;

    private static CookieOptions CookieOptions(HttpContext context) => new()
    {
        Secure = context.Request.IsHttps, HttpOnly = true, SameSite = SameSiteMode.Strict, Path = "/",
        MaxAge = TimeSpan.FromHours(12)
    };

    internal static bool AccountRequest(HttpContext context, IHostEnvironment environment)
    {
        if (!context.Request.IsHttps &&
            !(environment.IsDevelopment() && context.Connection.RemoteIpAddress is { } ip && System.Net.IPAddress.IsLoopback(ip)))
            return false;
        var origin = context.Request.Headers.Origin.ToString();
        return origin.Length == 0 ||
            string.Equals(origin, $"{context.Request.Scheme}://{context.Request.Host}", StringComparison.OrdinalIgnoreCase);
    }
}
