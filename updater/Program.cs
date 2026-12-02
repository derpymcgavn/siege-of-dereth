using System.Diagnostics;
using System.Globalization;
using System.IO.Compression;
using System.Security.Cryptography;
using System.Text.Json;
using System.Text.RegularExpressions;

try
{
    if (args is [var pid, var current, var tag, var renderer])
    {
        var play = AppContext.BaseDirectory;
        if (!File.Exists(Path.Combine(play, "Siege of Dereth.pck"))) throw new InvalidOperationException("Game installation missing.");
        var temp = Path.Combine(Path.GetTempPath(), "SiegeUpdater-" + Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(temp);
        var copy = Path.Combine(temp, "SiegeUpdater.exe");
        File.Copy(Environment.ProcessPath!, copy);
        var start = new ProcessStartInfo(copy) { UseShellExecute = false };
        foreach (var argument in new[] { "--apply", play, pid, current, tag, renderer })
            start.ArgumentList.Add(argument);
        using var worker = Process.Start(start);
        if (worker is null) throw new InvalidOperationException("The updater could not start.");
        return 0;
    }
    if (args is not ["--apply", var install, var process, var installed, var requested, var render])
        throw new InvalidOperationException("Open the updater from the game.");
    await Update.Apply(install, int.Parse(process, CultureInfo.InvariantCulture), installed, requested, render);
    return 0;
}
catch (Exception error)
{
    Console.Error.WriteLine("Update could not finish. " + error.Message);
    Console.Error.WriteLine("Press Enter to close this window.");
    if (!Console.IsInputRedirected) Console.ReadLine();
    return 1;
}

internal static class Update
{
    private const string Repo = "derpymcgavn/siege-of-dereth";
    private static readonly string[] Required = ["Siege of Dereth.exe", "Siege of Dereth.pck", "SiegeUpdater.exe"];
    private static readonly string[] Optional = ["Play with Compatibility.cmd", "Godot-License.txt"];

    internal static async Task Apply(string install, int pid, string installed, string tag, string renderer)
    {
        if (!Regex.IsMatch(tag, @"\Av[0-9]{1,3}(\.[0-9]{1,3}){2}\z") ||
            !Version.TryParse(installed, out var current) || Version.Parse(tag[1..]) <= current)
            throw new InvalidOperationException("The requested release is not newer.");
        var root = Path.GetFullPath(install);
        var stage = Path.Combine(root, ".update-" + Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(stage);
        var preserveBackup = false;
        try
        {
            var zipPath = Path.Combine(stage, "release.zip");
            using var http = new HttpClient { Timeout = TimeSpan.FromMinutes(20) };
            http.DefaultRequestHeaders.UserAgent.ParseAdd("Siege-of-Dereth-Updater/1");
            var asset = $"Siege-of-Dereth-{tag}-Windows-x64.zip";
            var expectedUrl = $"https://github.com/{Repo}/releases/download/{tag}/{asset}";
            using var release = JsonDocument.Parse(await http.GetByteArrayAsync($"https://api.github.com/repos/{Repo}/releases/tags/{tag}"));
            var metadata = release.RootElement;
            if (metadata.GetProperty("draft").GetBoolean() || metadata.GetProperty("prerelease").GetBoolean() ||
                metadata.GetProperty("tag_name").GetString() != tag)
                throw new InvalidDataException("GitHub did not return the requested published release.");
            var entry = metadata.GetProperty("assets").EnumerateArray().Single(item =>
                item.GetProperty("name").GetString() == asset && item.GetProperty("state").GetString() == "uploaded");
            var digest = entry.GetProperty("digest").GetString();
            var length = entry.GetProperty("size").GetInt64();
            if (entry.GetProperty("browser_download_url").GetString() != expectedUrl ||
                digest is null || !Regex.IsMatch(digest, @"\Asha256:[0-9a-f]{64}\z") || length is < 1 or > 2_147_483_648)
                throw new InvalidDataException("The Windows release metadata was invalid.");
            Console.WriteLine($"Downloading Siege of Dereth {tag} ({length / 1_048_576} MiB)...");
            using (var response = await http.GetAsync(expectedUrl, HttpCompletionOption.ResponseHeadersRead))
            {
                response.EnsureSuccessStatusCode();
                if (response.RequestMessage?.RequestUri?.Scheme != "https") throw new InvalidDataException("An insecure download was rejected.");
                using var limit = new CancellationTokenSource(TimeSpan.FromMinutes(20));
                await using var source = await response.Content.ReadAsStreamAsync(limit.Token);
                await using var target = File.Create(zipPath);
                var buffer = new byte[128 * 1024];
                long bytes = 0;
                int read, milestone = 10;
                while ((read = await source.ReadAsync(buffer, limit.Token)) != 0)
                {
                    bytes += read;
                    if (bytes > length) throw new InvalidDataException("The archive exceeded its published size.");
                    await target.WriteAsync(buffer.AsMemory(0, read), limit.Token);
                    if (100 * bytes / length >= milestone)
                    {
                        Console.WriteLine($"{100 * bytes / length}%");
                        milestone += 10;
                    }
                }
                if (bytes != length) throw new InvalidDataException("The archive size did not match GitHub.");
            }
            using (var stream = File.OpenRead(zipPath))
                if (!string.Equals(Convert.ToHexString(SHA256.HashData(stream)), digest[7..], StringComparison.OrdinalIgnoreCase))
                    throw new InvalidDataException("The update checksum did not match GitHub.");
            var files = Extract(zipPath, stage);
            try
            {
                using var game = Process.GetProcessById(pid);
                using var wait = new CancellationTokenSource(TimeSpan.FromSeconds(30));
                await game.WaitForExitAsync(wait.Token);
            }
            catch (ArgumentException) { }
            var moved = new List<string>();
            var replaced = new List<string>();
            try
            {
                foreach (var name in files)
                {
                    var target = Path.Combine(root, name);
                    if (File.Exists(target))
                    {
                        File.Move(target, Path.Combine(stage, name + ".previous"));
                        moved.Add(name);
                    }
                    File.Move(Path.Combine(stage, name), target);
                    replaced.Add(name);
                }
            }
            catch
            {
                preserveBackup = true;
                foreach (var name in replaced) File.Delete(Path.Combine(root, name));
                foreach (var name in moved) File.Move(Path.Combine(stage, name + ".previous"), Path.Combine(root, name));
                preserveBackup = false;
                throw;
            }
            Console.WriteLine($"Installed {tag}.");
            var start = new ProcessStartInfo(Path.Combine(root, Required[0])) { WorkingDirectory = root, UseShellExecute = true };
            if (renderer == "gl_compatibility")
            {
                start.ArgumentList.Add("--rendering-method");
                start.ArgumentList.Add(renderer);
            }
            using var relaunched = Process.Start(start);
        }
        finally
        {
            if (!preserveBackup)
            {
                try { Directory.Delete(stage, recursive: true); }
                catch (IOException) { }
                catch (UnauthorizedAccessException) { }
            }
            else Console.Error.WriteLine("Backup files are in " + stage);
        }
    }

    private static List<string> Extract(string zipPath, string stage)
    {
        using var zip = ZipFile.OpenRead(zipPath);
        var files = new List<string>();
        foreach (var name in Required.Concat(Optional))
        {
            var candidates = zip.Entries.Where(entry => entry.FullName == "Play/" + name).ToArray();
            if (candidates.Length == 0 && Optional.Contains(name)) continue;
            if (candidates.Length != 1 || candidates[0].Length < 1 || candidates[0].Length > 1_600_000_000)
                throw new InvalidDataException("The update is missing a valid " + name + ".");
            candidates[0].ExtractToFile(Path.Combine(stage, name));
            files.Add(name);
        }
        return files;
    }
}
