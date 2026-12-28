/*
 * Copyright (c) 2026 James Maes (KofTwentyTwo)
 * SPDX-License-Identifier: MIT
 */

using System.Runtime.CompilerServices;
using System.Runtime.InteropServices;
using System.Text;
using AngleSharp.Dom;
using AngleSharp.Html.Dom;
using MarkdownViewr.Windows.Core.Documents;


namespace MarkdownViewr2;

////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
/// <summary>Keep the Markdown parser and its allowlists in one managed implementation across native views.</summary> //
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
internal static unsafe class NativeRenderer
{
   ////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
   /// <summary>Borrow the UTF-8 input for this call and offer the host sanitized HTML through a synchronous callback.</summary> //
   ////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
   [UnmanagedCallersOnly(EntryPoint = "mdv_render_v1", CallConvs = [typeof(CallConvCdecl)])]
   public static int Render(uint version, byte* bytes, int count, void* context, delegate* unmanaged[Cdecl]<void*, byte*, int, int> receive)
   {
      if(version != 1)
      {
         return 1;
      }
      if(bytes == null || count is < 0 or > 3 * MarkdownRenderer.MaximumCharacters || receive == null)
      {
         return 2;
      }
      try
      {
         var input = new ReadOnlySpan<byte>(bytes, count);
         if(input.StartsWith(Encoding.UTF8.Preamble))
         {
            input = input[Encoding.UTF8.Preamble.Length..];
         }
         var utf8 = new UTF8Encoding(false, true);
         if(input.Length > MarkdownRenderer.MaximumCharacters && utf8.GetCharCount(input) > MarkdownRenderer.MaximumCharacters)
         {
            return 3;
         }
         string source = utf8.GetString(input);
         string html = MarkdownRenderer.CreateForNativeHost().Render(source);
         using IHtmlDocument page = new AngleSharp.Html.Parser.HtmlParser().ParseDocument(html);
         foreach(IElement element in page.QuerySelectorAll("input, img"))
         {
            string text = element.LocalName switch
            {
               "img" => element.GetAttribute("alt") ?? "",
               _ => element.HasAttribute("checked") ? "[x]" : "[ ]",
            };
            element.Replace(page.CreateTextNode(text));
         }
         foreach(IElement element in page.QuerySelectorAll("[href], [src]"))
         {
            element.RemoveAttribute("href");
            element.RemoveAttribute("src");
         }
         byte[] output = Encoding.UTF8.GetBytes(page.Body!.InnerHtml);
         fixed(byte* data = output)
         {
            return receive(context, data, output.Length) == 0 ? 0 : 4;
         }
      }
      catch(Exception)
      {
         return 3;
      }
   }
}
