/*
 * Copyright (c) 2026 James Maes (KofTwentyTwo)
 * SPDX-License-Identifier: MIT
 */

using System.Diagnostics;
using System.Text;


namespace MarkdownViewr2.Cli.Tests;

//////////////////////////////////////////////////////////////////////////////////////////////////////////////
/// <summary>Exercise the shipped entry point with real pipes, including redirected error output.</summary> //
//////////////////////////////////////////////////////////////////////////////////////////////////////////////
public sealed class CommandTests
{
   //////////////////////////////////////////////////////////////////////////////////////////////////////////
   /// <summary>Drain both pipes concurrently and fail fast on an accidental interactive prompt.</summary> //
   //////////////////////////////////////////////////////////////////////////////////////////////////////////
   private static async Task<(int Code, string Output, string Error)> RunAsync(byte[] input, params string[] arguments)
   {
      using var timeout = new CancellationTokenSource(TimeSpan.FromSeconds(30));
      var start = new ProcessStartInfo(Environment.GetEnvironmentVariable("DOTNET_HOST_PATH") ?? "dotnet")
      {
         RedirectStandardInput = true,
         RedirectStandardOutput = true,
         RedirectStandardError = true,
         StandardOutputEncoding = Encoding.UTF8,
         UseShellExecute = false,
      };
      start.ArgumentList.Add(Path.Combine(AppContext.BaseDirectory, "mdv.dll"));
      foreach(string argument in arguments)
      {
         start.ArgumentList.Add(argument);
      }
      using Process process = Process.Start(start)!;
      try
      {
         Task<string> output = process.StandardOutput.ReadToEndAsync(timeout.Token);
         Task<string> error = process.StandardError.ReadToEndAsync(timeout.Token);
         await process.StandardInput.BaseStream.WriteAsync(input, timeout.Token);
         process.StandardInput.Close();
         await process.WaitForExitAsync(timeout.Token);
         return (process.ExitCode, await output, await error);
      }
      finally
      {
         if(!process.HasExited)
         {
            process.Kill(entireProcessTree: true);
         }
      }
   }



   //////////////////////////////////////////////////////////////////////////////////////////////////////////////
   /// <summary>Automatic pipe mode never issues terminal commands, including decoded HTML entities.</summary> //
   //////////////////////////////////////////////////////////////////////////////////////////////////////////////
   [Fact]
   public async Task Main_PipedMarkdown_ReadsPlainTextAsync()
   {
      (int Code, string Output, string Error) result = await RunAsync(Encoding.UTF8.GetBytes("---\nsecret: 1\n---\n# Café\n\nA<br>**B** &#27;[2J\u009b\u202e"));
      Assert.Equal((0, "Café\nA\nB  [2J  \n", ""), result);
   }



   ///////////////////////////////////////////////////////////////////////////////////////////////////////////
   /// <summary>Do not execute raw markup or retrieve images. Preserve accessible labels in text.</summary> //
   ///////////////////////////////////////////////////////////////////////////////////////////////////////////
   [Fact]
   public async Task Main_UntrustedDocument_SanitizesBothViewsAsync()
   {
      byte[] input = "<script>alert(1)</script>\n\n- [x] done\n\n![Label](https://example.org/a.png)\n\n[bad](javascript:alert(1))"u8.ToArray();
      (int Code, string Output, string Error) html = await RunAsync(input, "--html", "-");
      Assert.Equal(0, html.Code);
      Assert.Empty(html.Error);
      Assert.Contains("default-src 'none'", html.Output, StringComparison.Ordinal);
      Assert.DoesNotContain("<script", html.Output, StringComparison.OrdinalIgnoreCase);
      Assert.DoesNotContain("javascript:", html.Output, StringComparison.OrdinalIgnoreCase);
      (int Code, string Output, string Error) text = await RunAsync(input, "--text", "-");
      Assert.Equal(0, text.Code);
      Assert.Empty(text.Error);
      Assert.Contains("• [x] done", text.Output, StringComparison.Ordinal);
      Assert.Contains("Label", text.Output, StringComparison.Ordinal);
      Assert.DoesNotContain("example.org", text.Output, StringComparison.Ordinal);
   }



   //////////////////////////////////////////////////////////////////////////////////////////////////////////////
   /// <summary>Heading order and labels follow the same parser as the GUI, even around code blocks.</summary> //
   //////////////////////////////////////////////////////////////////////////////////////////////////////////////
   [Fact]
   public async Task Main_FileWithSpaces_LeavesInputUntouchedAsync()
   {
      DirectoryInfo folder = Directory.CreateTempSubdirectory();
      try
      {
         string path = Path.Combine(folder.FullName, "example notes.md");
         const string Source = "# **One**\n\n```\n# hidden\n```\n\n## Two";
         await File.WriteAllTextAsync(path, Source, Encoding.UTF8);
         Assert.Equal((0, "# One\n## Two\n", ""), await RunAsync([], "--outline", path));
         Assert.Equal(Source, await File.ReadAllTextAsync(path));
      }
      finally
      {
         folder.Delete(recursive: true);
      }
   }



   ////////////////////////////////////////////////////////////////////////////////////////////////////////
   /// <summary>Usage errors and unreadable data have distinct exit codes and no result bytes.</summary> //
   ////////////////////////////////////////////////////////////////////////////////////////////////////////
   [Theory]
   [InlineData("--invalid", 2)]
   [InlineData("--tui", 2)]
   [InlineData("missing/private-document.md", 1)]
   public async Task Main_InvalidRequest_ReportsOnlyOnErrorPipeAsync(string argument, int expected)
   {
      (int Code, string Output, string Error) result = await RunAsync([], argument);
      Assert.Equal(expected, result.Code);
      Assert.Empty(result.Output);
      Assert.NotEmpty(result.Error);
      Assert.DoesNotContain("private-document", result.Error, StringComparison.Ordinal);
   }



   ////////////////////////////////////////////////////////////////////////////////////////////////////////
   /// <summary>Reject invalid bytes and over-limit streams before handing them to the parser.</summary> //
   ////////////////////////////////////////////////////////////////////////////////////////////////////////
   [Fact]
   public async Task Main_InvalidContent_RejectsWithoutOutputAsync()
   {
      byte[][] invalid = [[0xff], [0xff, 0xfe, 65, 0], new byte[16 * 1024 * 1024 + 1]];
      foreach(byte[] bytes in invalid)
      {
         (int Code, string Output, string Error) result = await RunAsync(bytes, "-");
         Assert.Equal(1, result.Code);
         Assert.Empty(result.Output);
         Assert.NotEmpty(result.Error);
      }
      Assert.Equal(2, (await RunAsync([], "--invalid", "file.md")).Code);
      Assert.Equal(2, (await RunAsync([], "--tui", "file.md")).Code);
      Assert.Contains("MarkdownViewr2", (await RunAsync([], "--help")).Output, StringComparison.Ordinal);
      Assert.NotEmpty((await RunAsync([], "--version")).Output);
   }


   //////////////////////////////////////////////////////////////////////////////////////////////////////////
   /// <summary>Headings cannot introduce extra outline entries through line breaks or entities.</summary> //
   //////////////////////////////////////////////////////////////////////////////////////////////////////////
   [Fact]
   public async Task Main_MultilineTitles_WritesOneLinePerHeadingAsync()
   {
      byte[] input = "Setext\nline\n===\n\n## a&#10;## fake\n\n<h1>Raw\n# fake</h1>"u8.ToArray();
      Assert.Equal((0, "# Setext line\n## a ## fake\n# Raw # fake\n", ""), await RunAsync(input, "--outline", "-"));
   }



   //////////////////////////////////////////////////////////////////////////////////////////////////////////
   /// <summary>Keep ordered lists distinct from bullets and preserve tabs in preformatted code.</summary> //
   //////////////////////////////////////////////////////////////////////////////////////////////////////////
   [Fact]
   public async Task Main_OrderedItemsAndCode_PreservesStructureAsync()
   {
      byte[] input = "3. three\n4. four\n\n```\n\tmake\n```"u8.ToArray();
      string text = (await RunAsync(input, "--text", "-")).Output;
      Assert.Contains("1. three\n2. four", text, StringComparison.Ordinal);
      Assert.Contains("\tmake", text, StringComparison.Ordinal);
      Assert.Contains("\tmake", (await RunAsync(input, "--html", "-")).Output, StringComparison.Ordinal);
   }
}
