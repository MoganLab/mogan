
/******************************************************************************
 * MODULE     : qt_utilities.hpp
 * DESCRIPTION: Utilities for QT
 * COPYRIGHT  : (C) 2008  Massimiliano Gubinelli
 *******************************************************************************
 * This software falls under the GNU general public license version 3 or later.
 * It comes WITHOUT ANY WARRANTY WHATSOEVER. For details, see the file LICENSE
 * in the root directory or <http://www.gnu.org/licenses/gpl-3.0.html>.
 ******************************************************************************/
#ifndef QT_UTILITIES_HPP
#define QT_UTILITIES_HPP

#include "message.hpp"
#include "tm_debug.hpp"

#include <QColor>
#include <QFont>
#include <QKeyEvent>
#include <QPoint>
#include <QRect>
#include <QSize>
#include <QString>
#include <QUrl>
#include <QWidget>
#include <iostream>

#if QT_VERSION >= 0x060000
#include <QStringList>
#else
class QStringList;
#endif
class QKeySequence;
class QDateTime;
class QMimeData;

typedef quartet<DI, DI, DI, DI> coord4;
typedef pair<DI, DI>            coord2;

void qt_dump (QObject* obj, int indent= 0);

/******************************************************************************
 * Conversion of data types
 ******************************************************************************/

QColor to_qcolor (const string&);
QColor to_qcolor (color c);
string from_qcolor (const QColor&);
color  to_color (const QColor&);

QRect  to_qrect (const coord4& p);
coord4 from_qrect (const QRect& rect);

QPoint to_qpoint (const coord2& p);
coord2 from_qpoint (const QPoint& pt);

QSize  to_qsize (const coord2& p);
QSize  to_qsize (DI w, DI h);
coord2 from_qsize (const QSize& s);

QFont to_qfont (int style, QFont font);
void  qt_apply_tm_style (QWidget* qwid, int style);
void  qt_apply_tm_style (QWidget* qwid, int style, color c);

QSize qt_decode_length (string width, string height, const QSize& ref,
                        const QFontMetrics& fm);

QKeySequence to_qkeysequence (string s);

QStringList   to_qstringlist (array<string> l);
array<string> from_qstringlist (const QStringList& l);

///// String conversion: Assumes UTF8 encodings both in QT and TeXmacs.

QString to_qstring (const string& s);
string  from_qstring (const QString& s);
QString utf8_to_qstring (const string& s);
QString latin1_to_qstring (const string& s);
string  from_qstring_utf8 (const QString& s);

/*! Returns a QString with the translation of the argument to the current
 language.

 NOTE: translations of gui items are always done in the scheme side using
 (translate stuff-to-translate), and this is enabled by default for most widgets
 displaying text. We need not and must not use Qt's mechanism for translations
 nor even this function, unless the strings to be translated are hardcoded in
 our code (which is wrong of course). While parsing widgets, etc. nothing is to
 be done wrt. translations.
 */
QString qt_translate (const string& s);

/******************************************************************************
 * Scheme string escaping
 ******************************************************************************/

string qt_scheme_quote (const QString& text);
string qt_scheme_quote_utf8 (const QString& text);

/// 最近条目点击到缺失文件时的统一红色提示（启动页 / Go 菜单 / File 菜单
/// glue 三处共用）；anchor 为空时回退当前活动窗口，默认实参供 glue 零参调用。
void qt_show_missing_recent_toast (QWidget* anchor= nullptr);

#ifdef OS_MACOS
QString fromNSUrl (const QUrl& url);
#endif

/******************************************************************************
 * File formats and their conversion. Other stuff.
 ******************************************************************************/

bool qt_supports (url u);
bool qt_image_size (url image, int& w, int& h);
bool qt_native_image_size (url image, int& w, int& h);

// Helper to load image from ramdisc URL (returns true if successful)
bool qt_load_image_from_ramdisc (url u, QImage& im);
void qt_pretty_image_size (int ww, int hh, string& w, string& h);
bool qt_pretty_image_size (url image, string& w, string& h);
void qt_convert_image (url image, url dest, int w= 0, int h= 0);
void qt_image_to_pdf (url image, url pdf, int w_pt= 0, int h_pt= 0, int dpi= 0);

string qt_application_directory ();

bool qt_print (bool&, bool&, string&, url&, string&, string&, string&, string&);

QPixmap as_pixmap (const QImage& im);

/******************************************************************************
 * Type checking
 ******************************************************************************/

inline void
check_type_void (blackbox bb, slot s) {
  if (!is_nil (bb)) {
    std::cerr << "[DEBUG] check_type_void failed, slot="
              << as_charp (as_string (s)) << std::endl;
    TM_FAILED ("type mismatch");
  }
}

template <class T>
inline void
check_type_id (int type_id, slot s) {
  if (type_id != type_helper<T>::id) {
    std::cerr << "[DEBUG] check_type_id failed, slot="
              << as_charp (as_string (s)) << " type_id=" << type_id
              << " expect=" << type_helper<T>::id << std::endl;
    TM_FAILED ("type mismatch");
  }
}

template <class T>
void
check_type (blackbox bb, slot s) {
  if (type_box (bb) != type_helper<T>::id) {
    std::cerr << "[DEBUG] check_type failed, slot=" << as_charp (as_string (s))
              << " type_box=" << type_box (bb)
              << " expect=" << type_helper<T>::id << std::endl;
    TM_FAILED ("type mismatch");
  }
}

template <class T1, class T2>
inline void
check_type (blackbox bb, string s) {
  check_type<pair<T1, T2>> (bb, s);
}

/*! the run-loop should exit when the number of windows is zero */
extern int nr_windows;

/******************************************************************************
 * Some debugging infrastucture
 ******************************************************************************/
extern tm_ostream& operator<< (tm_ostream& out, QRect rect);
extern tm_ostream& operator<< (tm_ostream& out, QSize size);

tm_ostream& operator<< (tm_ostream& out, coord4 c);
tm_ostream& operator<< (tm_ostream& out, coord2 c);

// deprecated, use check_type<T>(bb, slot) instead
// #define TYPE_CHECK(b) ASSERT (b, "type mismatch")

#define NOT_IMPLEMENTED(x)                                                     \
  {                                                                            \
    if (DEBUG_QT) debug_qt << x << " not implemented yet.\n";                  \
  }

string from_modifiers (Qt::KeyboardModifiers mods);
string from_key_press_event (const QKeyEvent* event);
string from_key_release_event (const QKeyEvent* event);

string qt_clipboard_format ();
string qt_clipboard_text ();
string qt_mime_html (const QMimeData* data);
string qt_clipboard_html ();
void   qt_clipboard_set_html (string html);

/******************************************************************************
 * 共享的零尺寸 dock 标题栏占位
 ******************************************************************************/

/** @brief 仅用于消 warning 的占位 widget，本身无任何视觉/行为作用。
 *
 *  QDockWidget::setTitleBarWidget(new QWidget) 可禁用标题栏，但空 QWidget
 *  的 minimumSizeHint() 默认返回 (-1,-1)，会被 QMainWindowLayout 当成 dock
 *  最小尺寸约束，从而触发 setMinimumSize 负尺寸警告。这里仅 override 两个
 *  hint 返回 (0,0) 提供有效约束，渲染效果与空 QWidget 完全一致。 */
class EmptyTitleBar : public QWidget {
public:
  QSize sizeHint () const override { return QSize (0, 0); }
  QSize minimumSizeHint () const override { return QSize (0, 0); }
};

/******************************************************************************
 * QML 宿主共用（QQuickWidget 场景图后端 / 主题上下文）
 ******************************************************************************/
class QQuickWidget;
// scene graph 固定 software 后端（幂等；图形 API 是进程级全局选择，须在
// 首个 QQuickWidget 构造前调用，各 QQuickWidget 宿主构造点统一走这里）
void qt_use_software_scene_graph ();
// tm_style_sheet 是否为深色主题（liii-night / *-dark 视为深色）
bool qt_is_dark_theme ();
// 注入 QML 主题共用 context property（dpScale / isDark，Theme 单例读取）
void qt_inject_theme_context (QQuickWidget* qw);

/******************************************************************************
 * PDF tab URL utilities
 ******************************************************************************/

bool is_pdf_tab_file (string file);

/******************************************************************************
 * DPI and scale factor utilities
 ******************************************************************************/
#include "qt_dpi_utils.hpp"

#endif // QT_UTILITIES_HPP
