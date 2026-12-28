/*
 * Copyright (c) 2026 James Maes (KofTwentyTwo)
 * SPDX-License-Identifier: MIT
 */

#include "../../core/mdv.h"
#include <fstream>
#include <iostream>
#include <iterator>
#include <pthread.h>
#include <string>

namespace
{
/*******************************************************************************
 ** The test receiver copies the bytes before returning to the managed caller.
 *******************************************************************************/
int32_t receive_html(void* context, const uint8_t* html, int32_t count) noexcept
{
   if(!context || count < 0 || (count && !html))
   {
      return 1;
   }
   try
   {
      auto& text = *static_cast<std::string*>(context);
      text.assign(count ? reinterpret_cast<const char*>(html) : "", static_cast<size_t>(count));
      return 0;
   }
   catch(...)
   {
      return 1;
   }
}



/*******************************************************************************
 ** Check that bad requests never deliver a partial document to the host.
 *******************************************************************************/
bool check_errors(MdvRender render)
{
   std::string text = "unchanged";
   const uint8_t input[]{0xff};
   bool ok = render(0, input, 0, &text, receive_html) == 1;
   ok = ok && render(2, input, 0, &text, receive_html) == 1;
   ok = ok && render(1, nullptr, 0, &text, receive_html) == 2;
   ok = ok && render(1, input, -1, &text, receive_html) == 2;
   ok = ok && render(1, input, 0, &text, nullptr) == 2;
   ok = ok && render(1, input, 48 * 1024 * 1024 + 1, &text, receive_html) == 2;
   const std::string oversized(16uz * 1024 * 1024 + 1, 'x');
   ok = ok && render(1, reinterpret_cast<const uint8_t*>(oversized.data()), static_cast<int32_t>(oversized.size()), &text, receive_html) == 3;
   ok = ok && render(1, input, 1, &text, receive_html) == 3;
   ok = ok && render(1, input, 0, nullptr, receive_html) == 4;
   return ok && text == "unchanged";
}



/*******************************************************************************
 ** Check the exported function with empty input, a BOM and hostile markup.
 *******************************************************************************/
bool check_content(MdvRender render)
{
   const uint8_t input[] = "\xef\xbb\xbf# Safe\n\n<script>hidden</script>\n\n[Read](https://example.org) ![Alt](file:///tmp/a)\n\n<div href=\"/d\" src=\"/s\">Text</div>\n";
   std::string html = "previous";
   bool ok = render(1, input, 0, &html, receive_html) == 0 && html.empty();
   ok = ok && render(1, input, sizeof(input) - 1, &html, receive_html) == 0;
   ok = ok && html.contains("<h1>Safe</h1>") && html.contains("Read") && html.contains("Alt");
   return ok && !html.contains("<script") && !html.contains("<img") && !html.contains("<div") && html.contains("&lt;div") && !html.contains("<a href") && !html.contains("example.org") && !html.contains("/tmp/a");
}



/*******************************************************************************
 ** Unclosed raw tables once joined independent Markdown blocks into a deep tree.
 *******************************************************************************/
void* render_nested(void* context)
{
   std::string html;
   std::string source;
   const auto render = [&]()
   {
      return mdv_render_v1(1, reinterpret_cast<const uint8_t*>(source.data()), static_cast<int32_t>(source.size()), &html, receive_html);
   };
   for(int index = 0; index < 5000; ++index)
   {
      source.append("<div>");
   }
   bool ok = render() == 0 && html.contains("&lt;div") && !html.contains("<div");
   for(const std::string prefix : {"> ", "- ", "*a "})
   {
      source.clear();
      for(int block = 0; block < 340; ++block)
      {
         for(int level = 0; level < 60; ++level)
         {
            source.append(prefix);
         }
         source.append("a <table><tr><td>");
         if(prefix == "*a ")
         {
            for(int level = 0; level < 60; ++level)
            {
               source.append(" a*");
            }
         }
         source.append("\n\n");
      }
      ok = ok && render() == 0 && html.contains("&lt;table") && !html.contains("<table");
   }
   return ok ? context : nullptr;
}



/*******************************************************************************
 ** Exercise a native caller with 512 KiB available rather than the main stack.
 *******************************************************************************/
bool check_small_stack()
{
   pthread_attr_t attributes{};
   if(pthread_attr_init(&attributes) != 0)
   {
      return false;
   }
   pthread_t thread{};
   int marker = 0;
   bool started = pthread_attr_setstacksize(&attributes, 512uz * 1024) == 0 && pthread_create(&thread, &attributes, render_nested, &marker) == 0;
   pthread_attr_destroy(&attributes);
   void* result = nullptr;
   return started && pthread_join(thread, &result) == 0 && result == &marker;
}
}



/*******************************************************************************
 ** Read the shared checklist so hosts can compare the same visible content.
 *******************************************************************************/
int main(int argc, char** argv)
{
   if(argc != 2 || !check_errors(mdv_render_v1) || !check_content(mdv_render_v1) || !check_small_stack())
   {
      std::cerr << "Native renderer contract failed.\n";
      return 1;
   }
   std::ifstream file(argv[1], std::ios::binary);
   const std::string source{std::istreambuf_iterator<char>(file), {}};
   std::string html;
   if(!file || source.size() > INT32_MAX || mdv_render_v1(1, reinterpret_cast<const uint8_t*>(source.data()), static_cast<int32_t>(source.size()), &html, receive_html) != 0)
   {
      return 1;
   }
   return html.contains("Packing list") && html.contains("[x] Passport") && html.contains("[ ] Camera") ? 0 : 1;
}
