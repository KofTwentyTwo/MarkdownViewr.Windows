/*
 * Copyright (c) 2026 James Maes (KofTwentyTwo)
 * SPDX-License-Identifier: MIT
 */

#include "../core/mdv.h"
#include <QApplication>
#include <QFile>
#include <QFileDialog>
#include <QFileInfo>
#include <QFontDatabase>
#include <QFutureWatcher>
#include <QLabel>
#include <QLineEdit>
#include <QMainWindow>
#include <QPushButton>
#include <QShortcut>
#include <QTabWidget>
#include <QTextBrowser>
#include <QToolBar>
#include <QtConcurrentRun>
#include <algorithm>
#include <fcntl.h>
#include <iostream>
#include <optional>
#include <sys/stat.h>
#include <unistd.h>

namespace
{
/*******************************************************************************
 ** Disallow resource reads even for local files embedded in sanitized HTML.
 *******************************************************************************/
class Reader final : public QTextBrowser
{
 public:
   /*******************************************************************************
    ** Return a valid empty resource so Qt cannot fall back to a file provider.
    *******************************************************************************/
   QVariant loadResource(int, const QUrl&) override
   {
      return QByteArray{};
   }
};



/*******************************************************************************
 ** Copy the result before the managed renderer releases its pinned buffer.
 *******************************************************************************/
int32_t receive_html(void* context, const uint8_t* html, int32_t html_bytes) noexcept
{
   try
   {
      if(!context || html_bytes < 0 || (!html && html_bytes != 0))
      {
         return 1;
      }
      *static_cast<QString*>(context) = QString::fromUtf8(reinterpret_cast<const char*>(html), html_bytes);
      return 0;
   }
   catch(...)
   {
      return 1;
   }
}



/*******************************************************************************
 ** Leave the previous document visible if the new file cannot be rendered.
 *******************************************************************************/
using Snapshot = std::optional<std::pair<QString, QString>>;



/*******************************************************************************
 ** Run file access and parsing off the event loop without borrowing widgets.
 *******************************************************************************/
Snapshot open_document(const QString& path, MdvRender render)
{
   constexpr int32_t limit_bytes = 48 * 1024 * 1024;
   QFile file;
   if(!QFileInfo(path).isFile())
   {
      return std::nullopt;
   }
   const int descriptor = ::open(QFile::encodeName(path).constData(), O_RDONLY | O_NONBLOCK | O_CLOEXEC | O_NOCTTY);
   if(descriptor < 0)
   {
      return std::nullopt;
   }
   if(!file.open(descriptor, QIODevice::ReadOnly, QFileDevice::AutoCloseHandle))
   {
      ::close(descriptor);
      return std::nullopt;
   }
   struct stat metadata{};
   if(::fstat(descriptor, &metadata) != 0 || !S_ISREG(metadata.st_mode) || metadata.st_size > limit_bytes)
   {
      return std::nullopt;
   }
   const auto input = file.read(limit_bytes + 1);
   QString html;
   if(file.error() != QFileDevice::NoError || input.size() > limit_bytes || render(1, reinterpret_cast<const uint8_t*>(input.constData()), static_cast<int32_t>(input.size()), &html, receive_html) != 0)
   {
      return std::nullopt;
   }
   return std::pair{html, QString::fromUtf8(input)};
}



/*******************************************************************************
 ** Lay out the file and search controls using the desktop's widget palette.
 *******************************************************************************/
void configure_toolbar(QMainWindow& window, QToolBar& toolbar, QPushButton& open, QLineEdit& search, QPushButton& next, QLabel& status)
{
   window.setWindowTitle("MarkdownViewr2");
   window.resize(900, 670);
   window.addToolBar(&toolbar);
   toolbar.setMovable(false);
   toolbar.setContentsMargins(10, 8, 10, 8);
   toolbar.setStyleSheet("QToolBar { spacing: 8px; padding: 8px; } QPushButton, QLineEdit { padding: 5px 10px; }");
   toolbar.addWidget(&open);
   toolbar.addSeparator();
   toolbar.addWidget(&search);
   toolbar.addWidget(&next);
   toolbar.addWidget(&status);
   search.setPlaceholderText("Find in document");
   search.setAccessibleName("Find in document");
}



/*******************************************************************************
 ** Only the reader pane accepts formatted output. Source always shows text.
 *******************************************************************************/
void configure_panes(QMainWindow& window, QTabWidget& tabs, Reader& reader, QTextEdit& source)
{
   window.setCentralWidget(&tabs);
   tabs.addTab(&reader, "&Reader");
   tabs.addTab(&source, "&Source");
   reader.document()->setDocumentMargin(34);
   source.document()->setDocumentMargin(24);
   auto reading_font = reader.font();
   reading_font.setPointSizeF(std::max(12.0, reading_font.pointSizeF()));
   reader.document()->setDefaultFont(reading_font);
   reader.document()->setDefaultStyleSheet("h1 { margin-bottom: 16px; } h2 { margin-top: 24px; margin-bottom: 12px; } li { margin-bottom: 6px; }");
   reader.setAccessibleName("Rendered document");
   source.setAccessibleName("Markdown source");
   reader.setOpenLinks(false);
   reader.setOpenExternalLinks(false);
   reader.setAcceptDrops(false);
   reader.setPlaceholderText("Open a Markdown file with Ctrl+O.");
   source.setReadOnly(true);
   source.setAcceptDrops(false);
   source.setFont(QFontDatabase::systemFont(QFontDatabase::FixedFont));
}
}



#ifdef MDV_TEST
#   include "integration.h"
#endif

/*******************************************************************************
 ** Do not let a document path become a Qt option, plugin path or URL.
 *******************************************************************************/
int main(int argument_count, char** arguments)
{
   if(argument_count < 1 || !arguments || !arguments[0] || argument_count > 2 || (argument_count == 2 && (!arguments[1] || !*arguments[1] || QString::fromUtf8(arguments[1]).toUtf8() != arguments[1])))
   {
      std::cerr << "Usage: MarkdownViewr2 [FILE]\n";
      return 2;
   }
   try
   {
      const char* path = argument_count == 2 ? arguments[1] : nullptr;
      MdvRender render = mdv_render_v1;
      int argc = 1;
      char* argv[] = {arguments[0], nullptr};
      QApplication app(argc, argv);
      QMainWindow window;
      QToolBar toolbar;
      QPushButton open("&Open…");
      QLineEdit search;
      QPushButton next("Find &next");
      QLabel status;
      QTabWidget tabs;
      Reader reader;
      QTextEdit source;
      QShortcut focus(QKeySequence::Find, &window);
      QShortcut open_file(QKeySequence::Open, &window);
      QShortcut advance(QKeySequence::FindNext, &window);
      configure_toolbar(window, toolbar, open, search, next, status);
      configure_panes(window, tabs, reader, source);
      QFutureWatcher<Snapshot> watcher;
      QString pending;
      const auto load = [&](const QString& filename)
      {
         if(filename.isEmpty() || !open.isEnabled())
         {
            return;
         }
         open.setEnabled(false);
         pending = filename.startsWith(':') ? "./" + filename : filename;
         status.setText("  Opening…");
         watcher.setFuture(QtConcurrent::run(open_document, pending, render));
      };
      QObject::connect(&watcher, &QFutureWatcher<Snapshot>::finished, &window, [&]()
                       {
         open.setEnabled(true);
         const auto result = watcher.result();
         if(!result)
         {
            status.setText("  Cannot read this file. Check UTF-8, size and access.");
            return;
         }
         reader.setPlaceholderText("This document is empty.");
         reader.setHtml(result->first);
         source.setPlainText(result->second);
         status.clear();
         tabs.setCurrentIndex(0);
         window.setWindowTitle(QFileInfo(pending).fileName() + " — MarkdownViewr2");
         reader.setFocus(); });
      const auto find_next = [&]()
      {
         if(!open.isEnabled())
         {
            return;
         }
         QTextEdit& page = tabs.currentIndex() == 0 ? static_cast<QTextEdit&>(reader) : source;
         status.clear();
         if(!search.text().isEmpty() && !page.find(search.text()))
         {
            const auto wrapped = page.document()->find(search.text());
            if(wrapped.isNull())
            {
               status.setText("  No matches");
            }
            else
            {
               page.setTextCursor(wrapped);
            }
         }
      };
      QObject::connect(&open_file, &QShortcut::activated, &open, &QPushButton::click);
      QObject::connect(&advance, &QShortcut::activated, &next, &QPushButton::click);
      QObject::connect(&open, &QPushButton::clicked, &window, [&]()
                       { load(QFileDialog::getOpenFileName(&window, "Open Markdown", {}, "Markdown (*.md *.markdown *.mdown *.mkd);;All files (*)")); });
      QObject::connect(&focus, &QShortcut::activated, &window, [&]()
                       { search.setFocus(); search.selectAll(); });
      QObject::connect(&next, &QPushButton::clicked, &window, find_next);
      QObject::connect(&search, &QLineEdit::returnPressed, &window, find_next);
#ifdef MDV_TEST
      if(!advance.keys().contains(QKeySequence(Qt::Key_F3)) || !check_files(render))
      {
         return 1;
      }
      QObject::connect(&watcher, &QFutureWatcher<Snapshot>::finished, &window, [&]()
                       {
         if(pending == "/dev/null")
         {
            QApplication::exit(!status.text().isEmpty() && reader.toPlainText().contains("Packing list") ? 0 : 1);
         }
         else if(!window.windowTitle().startsWith(pending.section('/', -1) + " — ") || !check_reader(window, tabs, reader, source, search, next, advance, status))
         {
            QApplication::exit(1);
         }
         else
         {
            load("/dev/null");
         } });
#endif
      if(path)
      {
         load(QString::fromUtf8(path));
      }
      window.show();
      int result = QApplication::exec();
      watcher.waitForFinished();
      return result;
   }
   catch(...)
   {
      return 1;
   }
}
