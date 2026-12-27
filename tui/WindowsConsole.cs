/*
 * Copyright (c) 2026 James Maes (KofTwentyTwo)
 * SPDX-License-Identifier: MIT
 */

using System.Runtime.InteropServices;
using System.Runtime.Versioning;


namespace MarkdownViewr2;

///////////////////////////////////////////////////////////////////////////////////////////////////////////////
/// <summary>Enable cursor control only on a Windows console that accepts virtual terminal output.</summary> //
///////////////////////////////////////////////////////////////////////////////////////////////////////////////
[SupportedOSPlatform("windows")]
internal sealed partial class WindowsConsole : IDisposable
{
   private const uint VirtualTerminal = 0x0005;
   private readonly nint _output = GetStdHandle(-11);
   private readonly uint _mode;



   //////////////////////////////////////////////////////////////////////////////////////////////////////////////////
   /// <summary>Remember the exact mode before enabling processed output and virtual terminal sequences.</summary> //
   //////////////////////////////////////////////////////////////////////////////////////////////////////////////////
   public WindowsConsole()
   {
      Enabled = GetConsoleMode(_output, out _mode) != 0 && SetConsoleMode(_output, _mode | VirtualTerminal) != 0;
   }



   /////////////////////////////////////////////////////////////////////////////////////////
   /// <summary>False when the host needs plain text instead of cursor control.</summary> //
   /////////////////////////////////////////////////////////////////////////////////////////
   public bool Enabled { get; }



   /////////////////////////////////////////////////////////////////////////////////////////////////
   /// <summary>The caller owns the handle and expects its original settings on return.</summary> //
   /////////////////////////////////////////////////////////////////////////////////////////////////
   public void Dispose()
   {
      if(Enabled)
      {
         _ = SetConsoleMode(_output, _mode);
      }
   }



   ////////////////////////////////////////////////////////////////////////////
   /// <summary>Borrow the output handle without taking ownership.</summary> //
   ////////////////////////////////////////////////////////////////////////////
   [LibraryImport("kernel32.dll")]
   [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
   private static partial nint GetStdHandle(int stream);



   ///////////////////////////////////////////////////////////////////
   /// <summary>Read the console mode before changing it.</summary> //
   ///////////////////////////////////////////////////////////////////
   [LibraryImport("kernel32.dll")]
   [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
   private static partial int GetConsoleMode(nint handle, out uint mode);



   //////////////////////////////////////////////////////////////////////
   /// <summary>Set only the borrowed console's output mode.</summary> //
   //////////////////////////////////////////////////////////////////////
   [LibraryImport("kernel32.dll")]
   [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
   private static partial int SetConsoleMode(nint handle, uint mode);
}
