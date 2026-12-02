using System.Collections.Concurrent;
using System.Net;
using System.Net.Http.Json;
using System.Net.Mail;
using System.Security.Cryptography;
using System.Text;
using System.Threading.Channels;

internal sealed class AccountSecurity(IConfiguration configuration, ILogger<AccountSecurity> log) : BackgroundService
{
    private readonly HttpClient http = new() { Timeout = TimeSpan.FromSeconds(6) };
    private readonly ConcurrentDictionary<string, DateTimeOffset> captchaTokens = new();
    private readonly Channel<Accounts.RecoveryMail> messages = Channel.CreateBounded<Accounts.RecoveryMail>(32);
    private string? SiteKey => configuration["siege_turnstile_site_key"];
    private string? Secret => configuration["siege_turnstile_secret"];
    private string? SmtpHost => configuration["siege_smtp_host"];
    private string? SmtpFrom => configuration["siege_smtp_from"];
    internal bool CaptchaRequired => !string.IsNullOrWhiteSpace(SiteKey) || !string.IsNullOrWhiteSpace(Secret);
    internal string CaptchaSiteKey => SiteKey ?? "";
    internal bool RecoveryEnabled => !string.IsNullOrWhiteSpace(SmtpHost) && Accounts.ValidEmail(SmtpFrom) is not null;

    private sealed record CaptchaReply(bool Success, string? Hostname, string? Action);

    internal async Task<bool> ValidateCaptcha(string? token, string action, HttpContext context)
    {
        if (!CaptchaRequired) return true;
        if (string.IsNullOrWhiteSpace(SiteKey) || string.IsNullOrWhiteSpace(Secret) ||
            token is not { Length: > 0 and <= 2048 }) return false;
        var now = DateTimeOffset.UtcNow;
        foreach (var expired in captchaTokens.Where(pair => pair.Value <= now))
            captchaTokens.TryRemove(expired);
        var digest = Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(token)));
        if (captchaTokens.Count >= 10_000 || !captchaTokens.TryAdd(digest, now.AddMinutes(5))) return false;
        try
        {
            using var payload = new FormUrlEncodedContent(new Dictionary<string, string>
            {
                ["secret"] = Secret,
                ["response"] = token
            });
            using var response = await http.PostAsync("https://challenges.cloudflare.com/turnstile/v0/siteverify", payload,
                context.RequestAborted);
            if (!response.IsSuccessStatusCode) return false;
            var verification = await response.Content.ReadFromJsonAsync<CaptchaReply>(context.RequestAborted);
            return verification is { Success: true } && verification.Action == action &&
                string.Equals(verification.Hostname, context.Request.Host.Host, StringComparison.OrdinalIgnoreCase);
        }
        catch (Exception error) when (error is HttpRequestException or OperationCanceledException or System.Text.Json.JsonException)
        {
            return false;
        }
    }

    internal bool QueueMail(Accounts.RecoveryMail? message) => message is null || messages.Writer.TryWrite(message);

    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        await foreach (var item in messages.Reader.ReadAllAsync(stoppingToken))
        {
            try
            {
                using var smtp = new SmtpClient(SmtpHost!,
                    int.TryParse(configuration["siege_smtp_port"], out var port) ? port : 587) { EnableSsl = true };
                if (configuration["siege_smtp_user"] is { Length: > 0 } user)
                    smtp.Credentials = new NetworkCredential(user, configuration["siege_smtp_password"]);
                var action = item.LinkPurpose == "reset" ? "Reset your Siege of Dereth password" : "Verify your Siege of Dereth recovery email";
                using var message = new MailMessage(SmtpFrom!, item.Address, action,
                    $"{action} using this one-time link:\n\nhttps://siege.derptide.net/#{item.LinkPurpose}={item.Code}\n\nIt expires in 30 minutes. If you did not request this, you can ignore this email.");
                using var limit = CancellationTokenSource.CreateLinkedTokenSource(stoppingToken);
                limit.CancelAfter(TimeSpan.FromSeconds(20));
                await smtp.SendMailAsync(message, limit.Token);
            }
            catch (Exception error) when (error is SmtpException or OperationCanceledException or ArgumentException or InvalidOperationException)
            {
                log.LogWarning("Recovery email could not be sent ({Type}).", error.GetType().Name);
            }
        }
    }

    public override void Dispose()
    {
        http.Dispose();
        base.Dispose();
    }
}
