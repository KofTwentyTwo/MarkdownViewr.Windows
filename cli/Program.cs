/*
 * Copyright (c) 2026 James Maes (KofTwentyTwo)
 * SPDX-License-Identifier: MIT
 */

using System.Globalization;
using System.Reflection;
using System.Text;
using AngleSharp.Dom;
using AngleSharp.Html.Dom;
using MarkdownViewr.Windows.Core.Documents;


namespace MarkdownViewr2;

///////////////////////////////////////////////////////////////////////////////////////////////////////////////////
/// <summary>Shares the Windows reader's parser and sanitation without initializing the Windows shell.</summary> //
///////////////////////////////////////////////////////////////////////////////////////////////////////////////////
internal static class Program
{
   private const string Usage = """
      MarkdownViewr2 - read a Markdown document
      mdv [--text | --html | --outline | --tui] FILE
      mdv --help | --version

      Use - for UTF-8 standard input. Piped output defaults to plain text.
      Open a file interactively to scroll. Press ? for help and q to quit.
      """;



   ////////////////////////////////////////////////////////////////////////////////////////////////////////////////
   /// <summary>Choose the interface before opening a document. Diagnostics never echo paths or input.</summary> //
   ////////////////////////////////////////////////////////////////////////////////////////////////////////////////
   private static int Main(string[] args)
   {
      Console.OutputEncoding = new UTF8Encoding(false);
      if(args is ["--help"])
      {
         Console.WriteLine(Usage);
         return 0;
      }
      if(args is ["--version"])
      {
         Console.WriteLine(typeof(Program).Assembly.GetCustomAttribute<AssemblyInformationalVersionAttribute>()!.InformationalVersion);
         return 0;
      }
      if(args.Length == 0 && Console.IsInputRedirected)
      {
         args = ["-"];
      }
      if(args is not ([_] or ["--text" or "--html" or "--outline" or "--tui", _]) ||
         (args[^1].StartsWith('-') && !string.Equals(args[^1], "-", StringComparison.Ordinal)))
      {
         Console.Error.WriteLine(Usage);
         return 2;
      }
      string path = args[^1];
      string? term = Environment.GetEnvironmentVariable("TERM");
      bool interactive = !string.Equals(path, "-", StringComparison.Ordinal) && !Console.IsInputRedirected && !Console.IsOutputRedirected &&
         !string.Equals(term, "dumb", StringComparison.Ordinal) && (OperatingSystem.IsWindows() || !string.IsNullOrEmpty(term));
      string mode = args.Length == 2 ? args[0] : interactive ? "--tui" : "--text";
      if(string.Equals(mode, "--tui", StringComparison.Ordinal) && !interactive)
      {
         Console.Error.WriteLine("mdv: --tui requires a file and an interactive terminal.");
         return 2;
      }

      try
      {
         string source = Read(path);
         string output = Render(source, mode);
         if(string.Equals(mode, "--tui", StringComparison.Ordinal))
         {
            return Pager.Show(output, required: args.Length == 2);
         }
         Console.Write(output);
         return 0;
      }
      catch(Exception error) when(error is IOException or UnauthorizedAccessException or ArgumentException or NotSupportedException)
      {
         Console.Error.WriteLine(error switch
         {
            FileNotFoundException or DirectoryNotFoundException => "mdv: file not found. Check the path.",
            UnauthorizedAccessException => "mdv: access denied. Choose a readable file.",
            DecoderFallbackException => "mdv: invalid UTF-8. Check the document encoding.",
            _ => "mdv: cannot read or render this document. Check access and the 16 Mi-character limit.",
         });
         return 1;
      }
   }



   /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
   /// <summary>Bound decoded text even when the stream has no length. Only accept a UTF-8 byte order mark.</summary> //
   /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
   private static string Read(string path)
   {
      using Stream stream = string.Equals(path, "-", StringComparison.Ordinal) ? Console.OpenStandardInput() : File.OpenRead(path);
      using var reader = new StreamReader(stream, new UTF8Encoding(true, true), detectEncodingFromByteOrderMarks: false);
      char[] buffer = new char[8192];
      var text = new StringBuilder();
      int count;
      while((count = reader.Read(buffer)) > 0)
      {
         if(count > MarkdownRenderer.MaximumCharacters - text.Length)
         {
            throw new IOException("Document size limit exceeded.");
         }
         text.Append(buffer, 0, count);
      }
      return text.ToString();
   }



   ////////////////////////////////////////////////////////////////////////////////////////////////////////////////
   /// <summary>Filter controls after decoding entities to prevent terminal commands hidden in markup.</summary> //
   ////////////////////////////////////////////////////////////////////////////////////////////////////////////////
   private static string Render(string source, string mode)
   {
      string result;
      if(string.Equals(mode, "--outline", StringComparison.Ordinal))
      {
         var outline = new DocumentOutline(source);
         result = string.Concat(outline.Headings.Select(h => new string('#', h.Level) + " " + string.Join(' ', h.Title.Split((char[]?)null, StringSplitOptions.RemoveEmptyEntries)) + "\n"));
      }
      else
      {
         string html = new MarkdownRenderer().Render(source);
         if(string.Equals(mode, "--html", StringComparison.Ordinal))
         {
            result = "<!doctype html><meta charset=utf-8><meta http-equiv=\"Content-Security-Policy\" content=\"default-src 'none'; base-uri 'none'\">\n" + html;
         }
         else
         {
            using IHtmlDocument page = new AngleSharp.Html.Parser.HtmlParser().ParseDocument(html);
            var numbers = new Dictionary<IElement, int>();
            foreach(IElement element in page.QuerySelectorAll("br, img, input, li, th, td"))
            {
               switch(element.LocalName)
               {
                  case "br":
                     element.Replace(page.CreateTextNode("\n"));
                     break;
                  case "img":
                     element.Replace(page.CreateTextNode(element.GetAttribute("alt") ?? ""));
                     break;
                  case "input":
                     element.Replace(page.CreateTextNode(element.HasAttribute("checked") ? "[x]" : "[ ]"));
                     break;
                  case "li" when element.ParentElement is { LocalName: "ol" } list:
                     int number = numbers.GetValueOrDefault(list) + 1;
                     numbers[list] = number;
                     element.Prepend(page.CreateTextNode(number.ToString(CultureInfo.InvariantCulture) + ". "));
                     break;
                  case "li":
                     element.Prepend(page.CreateTextNode("• "));
                     break;
                  default:
                     element.Append(page.CreateTextNode(" "));
                     break;
               }
            }
            result = page.Body!.TextContent;
         }
      }

      var safe = new StringBuilder(result.Length);
      foreach(char c in result.ReplaceLineEndings("\n"))
      {
         safe.Append(c is not ('\n' or '\t') && (char.IsControl(c) || c is '\u061c' or '\u200e' or '\u200f' or >= '\u202a' and <= '\u202e' or >= '\u2066' and <= '\u2069') ? ' ' : c);
      }
      return safe.ToString();
   }
}
