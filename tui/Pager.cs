/*
 * Copyright (c) 2026 James Maes (KofTwentyTwo)
 * SPDX-License-Identifier: MIT
 */

using System.Globalization;
using System.Runtime.InteropServices;
using System.Text;


namespace MarkdownViewr2;

//////////////////////////////////////////////////////////////////////////////////////////////////
/// <summary>A read-only viewport. Only the host supplies terminal control sequences.</summary> //
//////////////////////////////////////////////////////////////////////////////////////////////////
internal static class Pager
{
   //////////////////////////////////////////////////////////////////////////////////////////////////////////
   /// <summary>Use the alternate screen and let Ctrl+C unwind through the same cleanup as quit.</summary> //
   //////////////////////////////////////////////////////////////////////////////////////////////////////////
   public static int Show(string document, bool required)
   {
      using WindowsConsole? console = OperatingSystem.IsWindows() ? new WindowsConsole() : null;
      if(OperatingSystem.IsWindows() && !console!.Enabled)
      {
         if(required)
         {
            Console.Error.WriteLine("mdv: --tui requires virtual terminal output.");
            return 2;
         }
         Console.Write(document);
         return 0;
      }

      string[] lines = document.Split('\n');
      int exit = 0;
      using var stopped = new ManualResetEventSlim();
      using var interrupt = PosixSignalRegistration.Create(PosixSignal.SIGINT, Stop);
      using var terminate = PosixSignalRegistration.Create(PosixSignal.SIGTERM, Stop);
      using PosixSignalRegistration? hangup = OperatingSystem.IsWindows() ? null : PosixSignalRegistration.Create(PosixSignal.SIGHUP, Stop);
      using PosixSignalRegistration? quit = OperatingSystem.IsWindows() ? null : PosixSignalRegistration.Create(PosixSignal.SIGQUIT, Stop);
      try
      {
         return RunScreen(lines, ref exit);
      }
      catch(IOException) when(!OperatingSystem.IsWindows())
      {
         ////////////////////////////////////////////////////////////////////////////
         // A disconnect can interrupt cleanup before the signal handler runs.     //
         ////////////////////////////////////////////////////////////////////////////
         return stopped.Wait(TimeSpan.FromSeconds(1)) ? Volatile.Read(ref exit) : 129;
      }

      /////////////////////////////////////////////////////////////////////////////
      // Leave screen cleanup to the main thread even for an external interrupt. //
      /////////////////////////////////////////////////////////////////////////////
      void Stop(PosixSignalContext signal)
      {
         signal.Cancel = true;
         Volatile.Write(ref exit, signal.Signal switch
         {
            PosixSignal.SIGHUP => 129,
            PosixSignal.SIGINT => 130,
            PosixSignal.SIGQUIT => 131,
            _ => 143,
         });
         stopped.Set();
      }
   }



   ////////////////////////////////////////////////////////////////////////////////////////////////////////////////
   /// <summary>Restore input handling and the previous screen even when painting or navigation fails.</summary> //
   ////////////////////////////////////////////////////////////////////////////////////////////////////////////////
   private static int RunScreen(string[] lines, ref int exit)
   {
      bool previous = Console.TreatControlCAsInput;
      try
      {
         Console.TreatControlCAsInput = true;
         Console.Write("\x1b[?1049h\x1b[?25l");
         return Navigate(lines, ref exit);
      }
      finally
      {
         Console.TreatControlCAsInput = previous;
         Console.Write("\x1b[0m\x1b[?25h\x1b[?1049l");
      }
   }



   ///////////////////////////////////////////////////////////////////////////////////////////
   /// <summary>Preserve the reading position when switching to help or resizing.</summary> //
   ///////////////////////////////////////////////////////////////////////////////////////////
   private static int Navigate(string[] lines, ref int exit)
   {
      int top = 0;
      int left = 0;
      bool help = false;
      int longest = lines.Max(line => line.EnumerateRunes().Count());
      while(Volatile.Read(ref exit) == 0)
      {
         int width = Math.Max(1, Console.WindowWidth - 1);
         int rows = Math.Max(1, Console.WindowHeight - 2);
         int last = Math.Max(0, lines.Length - rows);
         top = Math.Clamp(top, 0, last);
         Paint(lines, top, left, rows, width, help);
         if(!WaitForKey(width, rows, ref exit))
         {
            continue;
         }
         ConsoleKeyInfo key = Console.ReadKey(intercept: true);
         switch(key.Key, key.KeyChar)
         {
            case (_, '\u0003'):
               return 130;
            case (ConsoleKey.Escape, _) or (_, 'q'):
               return 0;
            case (_, '?'):
               help = !help;
               break;
            case (_, _) when help:
               break;
            case (ConsoleKey.DownArrow, _) or (_, 'j'):
               top++;
               break;
            case (ConsoleKey.UpArrow, _) or (_, 'k'):
               top--;
               break;
            case (ConsoleKey.PageDown, _) or (_, ' '):
               top += rows;
               break;
            case (ConsoleKey.PageUp, _):
               top -= rows;
               break;
            case (ConsoleKey.Home, _) or (_, 'g'):
               top = 0;
               left = 0;
               break;
            case (ConsoleKey.End, _) or (_, 'G'):
               top = last;
               break;
            case (ConsoleKey.LeftArrow, _) or (_, 'h'):
               left = Math.Max(0, left - Math.Min(8, Math.Max(1, width / 2)));
               break;
            case (ConsoleKey.RightArrow, _) or (_, 'l'):
               left = Math.Min(Math.Max(0, longest - 1), left + Math.Min(8, Math.Max(1, width / 2)));
               break;
         }
      }
      return Volatile.Read(ref exit);
   }



   ////////////////////////////////////////////////////////////////////////////////////////////
   /// <summary>Wake for either a key press or a change to the available viewport.</summary> //
   ////////////////////////////////////////////////////////////////////////////////////////////
   private static bool WaitForKey(int width, int rows, ref int exit)
   {
      while(Volatile.Read(ref exit) == 0 && !Console.KeyAvailable && width == Math.Max(1, Console.WindowWidth - 1) && rows == Math.Max(1, Console.WindowHeight - 2))
      {
         Thread.Sleep(60);
      }
      return Volatile.Read(ref exit) == 0 && Console.KeyAvailable;
   }



   ////////////////////////////////////////////////////////////////////////////////////////////////////////////////
   /// <summary>Draw a complete frame only on navigation or resize, keeping status separate from text.</summary> //
   ////////////////////////////////////////////////////////////////////////////////////////////////////////////////
   private static void Paint(string[] lines, int top, int left, int rows, int width, bool help)
   {
      string[] tips = ["j/k or arrows    scroll", "h/l              pan", "Space / PgUp     page", "g / G            start / end", "?                close help", "q / Esc          quit"];
      var frame = new StringBuilder("\x1b[H\x1b[2J\x1b[1;36m");
      frame.Append(Slice(help ? " MarkdownViewr2   /   Keys" : " MarkdownViewr2   /   Reader", 0, width)).Append("\x1b[0m");
      for(int row = 0; row < rows; row++)
      {
         string[] source = help ? tips : lines;
         int index = help ? row : row + top;
         if(index >= source.Length)
         {
            break;
         }
         frame.Append(CultureInfo.InvariantCulture, $"\x1b[{row + 2};1H").Append(Slice(source[index], help ? 0 : left, width));
      }
      string footer = string.Create(CultureInfo.InvariantCulture, $" {top + 1}/{lines.Length}   ? help   q quit");
      frame.Append(CultureInfo.InvariantCulture, $"\x1b[{rows + 2};1H\x1b[7m").Append(Slice(footer, 0, width)).Append("\x1b[0m");
      Console.Write(frame.ToString());
   }



   /////////////////////////////////////////////////////////////////////////////////////////////////////////////////
   /// <summary>Pan by character without cutting a surrogate pair. Reserve two columns for wide glyphs.</summary> //
   /////////////////////////////////////////////////////////////////////////////////////////////////////////////////
   private static string Slice(string text, int left, int width)
   {
      var visible = new StringBuilder();
      int offset = 0;
      foreach(Rune rune in text.EnumerateRunes())
      {
         offset += rune.Utf16SequenceLength;
         if(left-- > 0)
         {
            continue;
         }
         int cells = rune.Value == '\t' ? 4 : rune.IsAscii ? 1 : 2;
         if(cells > width || (cells == width && offset < text.Length))
         {
            visible.Append('>');
            break;
         }
         width -= cells;
         if(rune.Value == '\t')
         {
            visible.Append(' ', cells);
         }
         else
         {
            visible.Append(rune);
         }
      }
      return visible.ToString();
   }
}
