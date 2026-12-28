/*
 * Copyright (c) 2026 James Maes (KofTwentyTwo)
 * SPDX-License-Identifier: MIT
 */

#ifndef MDV_LINUX_INTEGRATION_H
#define MDV_LINUX_INTEGRATION_H

#include <QTemporaryFile>

namespace
{
/*******************************************************************************
 ** Exercise real regular files before checking recovery from a special file.
 *******************************************************************************/
bool check_files(MdvRender render)
{
   QTemporaryFile file;
   if(!file.open())
   {
      return false;
   }
   const auto empty = open_document(file.fileName(), render);
   if(!empty || !empty->first.isEmpty() || !empty->second.isEmpty())
   {
      return false;
   }
   if(file.write("\xff", 1) != 1 || !file.flush() || open_document(file.fileName(), render))
   {
      return false;
   }
   const MdvRender accept_any = [](uint32_t, const uint8_t*, int32_t, void*, MdvReceive) -> int32_t
   {
      return 0;
   };
   return file.resize(48 * 1024 * 1024 + 1) && !open_document(file.fileName(), accept_any);
}



/*******************************************************************************
 ** Search both panes in the real window, checking that the input stays passive.
 *******************************************************************************/
bool check_reader(QMainWindow& window, QTabWidget& tabs, Reader& reader, QTextEdit& source, QLineEdit& search, QPushButton& next, QShortcut& advance, const QLabel& status)
{
   bool ok = reader.isReadOnly() && source.isReadOnly() && !reader.openLinks() && !reader.openExternalLinks();
   ok = ok && reader.toPlainText().contains("Packing list") && source.toPlainText().startsWith("# Packing list");
   ok = ok && reader.toPlainText().contains("[x] Passport") && reader.toPlainText().contains("[ ] Camera");
   reader.moveCursor(QTextCursor::End);
   const auto end = reader.textCursor().position();
   search.setText("Missing phrase");
   next.click();
   ok = ok && status.text().trimmed() == "No matches" && reader.textCursor().position() == end;
   search.setText("Passport");
   advance.activated();
   ok = ok && status.text().isEmpty() && reader.textCursor().selectedText() == "Passport";
   next.click();
   ok = ok && reader.textCursor().selectedText() == "Passport";
   tabs.setCurrentIndex(1);
   next.click();
   ok = ok && source.textCursor().selectedText() == "Passport";
   search.setText("Missing phrase");
   next.click();
   ok = ok && status.text().trimmed() == "No matches" && source.textCursor().selectedText() == "Passport";
   search.setText("Passport");
   next.click();
   ok = ok && status.text().isEmpty() && source.textCursor().selectedText() == "Passport";
   tabs.setCurrentIndex(0);
   ok = ok && !reader.acceptDrops() && !source.acceptDrops();
   return ok && window.grab().save("reader.png");
}
}

#endif
