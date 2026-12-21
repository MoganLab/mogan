/******************************************************************************
 * MODULE     : qt_outline_widget_test.cpp
 * DESCRIPTION: Tests for OutlineWidget & OutlineBridge (PDF & Document ToC)
 * COPYRIGHT  : (C) 2026 Mogan STEM
 ******************************************************************************/

#include "base.hpp"
#include "converter.hpp"
#include "dictionary.hpp"
#include "preferences.hpp"
#include "qt_dpi_utils.hpp"
#include "qt_pdf_outline_widget.hpp"
#include "qt_pdf_toolbar.hpp"
#include "qt_utilities.hpp"
#include <QMainWindow>
#include <QQuickItem>
#include <QSignalSpy>
#include <QToolBar>
#include <QtTest/QtTest>

class TestOutlineWidget : public QObject {
  Q_OBJECT

private slots:
  void init () {
    init_lolly ();
    set_preference ("outline sidebar", "on");
  }
  void cleanup () { cleanup_qt_top_level_widgets (); }

  void test_creation () {
    OutlineWidget* widget= new OutlineWidget ("目录");
    QVERIFY (widget != nullptr);
    QVERIFY (widget->bridge () != nullptr);
    QVERIFY (!widget->hasContent ());
    delete widget;
  }

  void test_title_and_translation () {
    OutlineBridge bridge;
    QCOMPARE (bridge.title (), qt_translate ("Outline"));

    string tr1=
        cork_to_utf8 (translate (string ("Outline"), "english", "chinese"));
    QCOMPARE (utf8_to_qstring (tr1), QString ("大纲"));

    string tr2=
        cork_to_utf8 (translate (string ("outline"), "english", "chinese"));
    QCOMPARE (utf8_to_qstring (tr2), QString ("大纲"));
  }

  void test_setOutline_pdf () {
    OutlineWidget* widget= new OutlineWidget ("目录");

    QVector<PdfOutlineItem> outline;
    PdfOutlineItem          c1;
    c1.title= "Chapter 1";
    c1.page = 0; // 0-based -> 1-based page 1

    PdfOutlineItem s1;
    s1.title= "Section 1.1";
    s1.page = 1; // 0-based -> 2
    c1.children.append (s1);

    PdfOutlineItem c2;
    c2.title= "Chapter 2";
    c2.page = 5; // 0-based -> 6

    outline.append (c1);
    outline.append (c2);

    widget->setOutline (outline);
    QVERIFY (widget->hasContent ());

    QVariantList model= widget->bridge ()->outlineModel ();
    QCOMPARE (model.size (), 2);

    QVariantMap top0= model.at (0).toMap ();
    QCOMPARE (top0.value ("title").toString (), QString ("Chapter 1"));
    QCOMPARE (top0.value ("page").toString (), QString ("1"));
    QCOMPARE (top0.value ("target").toString (), QString ("1"));

    QVariantList children0= top0.value ("children").toList ();
    QCOMPARE (children0.size (), 1);
    QVariantMap child0= children0.at (0).toMap ();
    QCOMPARE (child0.value ("title").toString (), QString ("Section 1.1"));
    QCOMPARE (child0.value ("page").toString (), QString ("2"));

    QVariantMap top1= model.at (1).toMap ();
    QCOMPARE (top1.value ("title").toString (), QString ("Chapter 2"));
    QCOMPARE (top1.value ("page").toString (), QString ("6"));

    delete widget;
  }

  void test_setOutline_editor_nested () {
    OutlineWidget* widget= new OutlineWidget ("目录");

    QVector<OutlineItem> outline;
    OutlineItem          sec1;
    sec1.title = "1 相关文档";
    sec1.target= "0:1";

    OutlineItem sub1;
    sub1.title = "1.1 内部规范";
    sub1.target= "0:1:0";
    sec1.children.append (sub1);

    OutlineItem sec2;
    sec2.title = "2 如何验收";
    sec2.target= "0:2";

    outline.append (sec1);
    outline.append (sec2);

    widget->setOutline (outline);
    QVERIFY (widget->hasContent ());

    QVariantList model= widget->bridge ()->outlineModel ();
    QCOMPARE (model.size (), 2);

    QVariantMap item0= model.at (0).toMap ();
    QCOMPARE (item0.value ("title").toString (), QString ("1 相关文档"));
    QCOMPARE (item0.value ("target").toString (), QString ("0:1"));

    QVariantList subList= item0.value ("children").toList ();
    QCOMPARE (subList.size (), 1);
    QVariantMap subItem= subList.at (0).toMap ();
    QCOMPARE (subItem.value ("title").toString (), QString ("1.1 内部规范"));
    QCOMPARE (subItem.value ("target").toString (), QString ("0:1:0"));

    delete widget;
  }

  void test_outlineActivated_signal () {
    OutlineWidget* widget= new OutlineWidget ("目录");

    QVector<OutlineItem> outline;
    OutlineItem          item;
    item.title = "Test Chapter";
    item.target= "0:3:1";
    outline.append (item);

    widget->setOutline (outline);

    QSignalSpy spy (widget, &OutlineWidget::outlineActivated);

    widget->bridge ()->itemClicked ("0", "0:3:1");

    QCOMPARE (spy.count (), 1);
    QCOMPARE (spy.takeFirst ().at (0).toString (), QString ("0:3:1"));

    delete widget;
  }

  void test_setOutline_preference_off () {
    set_preference ("outline sidebar", "off");
    OutlineWidget* widget= new OutlineWidget ("目录");

    QVector<OutlineItem> outline;
    OutlineItem          item;
    item.title = "Chapter 1";
    item.target= "0";
    outline.append (item);

    widget->setOutline (outline);
    QVERIFY (widget->hasContent ());
    QVERIFY (!widget->isVisible ());

    delete widget;
    set_preference ("outline sidebar", "on");
  }

  void test_clear_and_hasContent () {
    OutlineWidget* widget= new OutlineWidget ("目录");
    QVERIFY (!widget->hasContent ());

    QVector<OutlineItem> outline;
    OutlineItem          item;
    item.title = "Item";
    item.target= "0";
    outline.append (item);
    widget->setOutline (outline);
    QVERIFY (widget->hasContent ());

    widget->clear ();
    QVERIFY (!widget->hasContent ());
    QVERIFY (!widget->isVisible ());

    delete widget;
  }

  void test_closeRequested () {
    OutlineWidget* widget= new OutlineWidget ("目录");
    widget->show ();
    QVERIFY (widget->isVisible ());

    widget->bridge ()->closeOutline ();
    QVERIFY (!widget->isVisible ());

    delete widget;
  }

  void test_pdf_toolbar_outline_toggle_creation () {
    PdfToolBar*  toolBar= new PdfToolBar ("pdf toolbar");
    QToolButton* btn=
        toolBar->findChild<QToolButton*> ("pdf-toggle-outline-btn");
    QVERIFY (btn != nullptr);
    QVERIFY (btn->isCheckable ());
    QVERIFY (!btn->isChecked ());
    delete toolBar;
  }

  void test_pdf_toolbar_outline_toggle_api () {
    PdfToolBar*  toolBar= new PdfToolBar ("pdf toolbar");
    QToolButton* btn=
        toolBar->findChild<QToolButton*> ("pdf-toggle-outline-btn");
    QVERIFY (btn != nullptr);

    toolBar->setOutlineChecked (true);
    QVERIFY (btn->isChecked ());

    toolBar->setOutlineChecked (false);
    QVERIFY (!btn->isChecked ());

    toolBar->setOutlineEnabled (false);
    QVERIFY (!btn->isEnabled ());

    toolBar->setOutlineEnabled (true);
    QVERIFY (btn->isEnabled ());

    delete toolBar;
  }

  void test_pdf_toolbar_outline_toggle_signal () {
    PdfToolBar*  toolBar= new PdfToolBar ("pdf toolbar");
    QToolButton* btn=
        toolBar->findChild<QToolButton*> ("pdf-toggle-outline-btn");
    QVERIFY (btn != nullptr);

    QSignalSpy spy (toolBar, &PdfToolBar::toggleOutlineClicked);
    btn->click ();
    QCOMPARE (spy.count (), 1);

    delete toolBar;
  }

  static QVariantMap makeTestNode (const QString& id, const QString& title,
                                   const QVariantList& children= {}) {
    QVariantMap map;
    map["id"]      = id;
    map["title"]   = title;
    map["children"]= children;
    return map;
  }

  void test_defaultExpandedMap_empty () {
    QVariantMap map= OutlineBridge::computeDefaultExpandedMap ({});
    QVERIFY (map.isEmpty ());
  }

  void test_defaultExpandedMap_rule1_single_child () {
    // 6027_01: Part I -> Chapter 1, Chapter 2
    QVariantList chaps;
    chaps.append (makeTestNode ("0/0", "Chapter 1"));
    chaps.append (makeTestNode ("0/1", "Chapter 2"));
    QVariantList root;
    root.append (makeTestNode ("0", "Part I", chaps));

    QVariantMap map= OutlineBridge::computeDefaultExpandedMap (root);
    QCOMPARE (map.value ("0").toBool (), true);
  }

  void test_defaultExpandedMap_rule1_chain () {
    // 6027_02: Part I -> Chapter 1 -> Section 1, Section 2
    QVariantList secs;
    secs.append (makeTestNode ("0/0/0", "Section 1"));
    secs.append (makeTestNode ("0/0/1", "Section 2"));
    QVariantList chaps;
    chaps.append (makeTestNode ("0/0", "Chapter 1", secs));
    QVariantList root;
    root.append (makeTestNode ("0", "Part I", chaps));

    QVariantMap map= OutlineBridge::computeDefaultExpandedMap (root);
    QCOMPARE (map.value ("0").toBool (), true);
    QCOMPARE (map.value ("0/0").toBool (), true);
  }

  void test_defaultExpandedMap_rule1_sibling_leaf () {
    // 6027_03: Chapter 1 (with 30 sections) and Chapter* (leaf)
    QVariantList secs;
    for (int i= 0; i < 30; ++i) {
      secs.append (
          makeTestNode (QString ("0/%1").arg (i), QString ("Sec %1").arg (i)));
    }
    QVariantList root;
    root.append (makeTestNode ("0", "Chapter 1", secs));
    root.append (makeTestNode ("1", "Appendix"));

    QVariantMap map= OutlineBridge::computeDefaultExpandedMap (root);
    // Sibling leaf blocks Rule 1; 30 sections exceed threshold for Rule 2
    QCOMPARE (map.value ("0").toBool (), false);
  }

  void test_defaultExpandedMap_rule2_large_book () {
    // 6027_04: 10 Chapters, each with 5 Sections (total 60 > 30)
    QVariantList root;
    for (int c= 0; c < 10; ++c) {
      QVariantList secs;
      for (int s= 0; s < 5; ++s) {
        secs.append (makeTestNode (QString ("%1/%2").arg (c).arg (s), "Sec"));
      }
      root.append (makeTestNode (QString::number (c),
                                 QString ("Chapter %1").arg (c), secs));
    }

    QVariantMap map= OutlineBridge::computeDefaultExpandedMap (root);
    for (int c= 0; c < 10; ++c) {
      QCOMPARE (map.value (QString::number (c)).toBool (), false);
    }
  }

  void test_defaultExpandedMap_rule2_small_article () {
    // 6027_05: 3 Chapters, each with 2 Sections (total 9 <= 30)
    QVariantList root;
    for (int c= 0; c < 3; ++c) {
      QVariantList secs;
      for (int s= 0; s < 2; ++s) {
        secs.append (makeTestNode (QString ("%1/%2").arg (c).arg (s), "Sec"));
      }
      root.append (makeTestNode (QString::number (c),
                                 QString ("Chapter %1").arg (c), secs));
    }

    QVariantMap map= OutlineBridge::computeDefaultExpandedMap (root);
    for (int c= 0; c < 3; ++c) {
      QCOMPARE (map.value (QString::number (c)).toBool (), true);
    }
  }

  void test_defaultExpandedMap_rule2_boundary_30_and_31 () {
    // 6027_06: 5 Chapters, each 5 Sections = 30 <= 30 -> all expand
    QVariantList root30;
    for (int c= 0; c < 5; ++c) {
      QVariantList secs;
      for (int s= 0; s < 5; ++s) {
        secs.append (makeTestNode (QString ("%1/%2").arg (c).arg (s), "Sec"));
      }
      root30.append (makeTestNode (QString::number (c),
                                   QString ("Chapter %1").arg (c), secs));
    }
    QVariantMap map30= OutlineBridge::computeDefaultExpandedMap (root30);
    for (int c= 0; c < 5; ++c) {
      QCOMPARE (map30.value (QString::number (c)).toBool (), true);
    }

    // 6027_07: 5 Chapters, 4 with 5, 1 with 6 = 31 > 30 -> all collapsed
    QVariantList root31;
    for (int c= 0; c < 5; ++c) {
      QVariantList secs;
      int          count= (c == 4) ? 6 : 5;
      for (int s= 0; s < count; ++s) {
        secs.append (makeTestNode (QString ("%1/%2").arg (c).arg (s), "Sec"));
      }
      root31.append (makeTestNode (QString::number (c),
                                   QString ("Chapter %1").arg (c), secs));
    }
    QVariantMap map31= OutlineBridge::computeDefaultExpandedMap (root31);
    for (int c= 0; c < 5; ++c) {
      QCOMPARE (map31.value (QString::number (c)).toBool (), false);
    }
  }

  void test_defaultExpandedMap_rule2_deep_three_levels () {
    // 6027_08: 2 Chapters, each 2 Sections, each 2 Subsections = 14 <= 30
    QVariantList root;
    for (int c= 0; c < 2; ++c) {
      QVariantList secs;
      for (int s= 0; s < 2; ++s) {
        QVariantList subs;
        for (int sub= 0; sub < 2; ++sub) {
          subs.append (makeTestNode (
              QString ("%1/%2/%3").arg (c).arg (s).arg (sub), "Sub"));
        }
        secs.append (
            makeTestNode (QString ("%1/%2").arg (c).arg (s), "Sec", subs));
      }
      root.append (makeTestNode (QString::number (c),
                                 QString ("Chapter %1").arg (c), secs));
    }

    QVariantMap map= OutlineBridge::computeDefaultExpandedMap (root);
    for (int c= 0; c < 2; ++c) {
      QCOMPARE (map.value (QString::number (c)).toBool (), true);
      for (int s= 0; s < 2; ++s) {
        QCOMPARE (map.value (QString ("%1/%2").arg (c).arg (s)).toBool (),
                  true);
      }
    }
  }

  void test_bridge_defaultExpandedMap_and_activeId_reset () {
    OutlineBridge bridge;
    QCOMPARE (bridge.currentId (), QString ());

    QVector<OutlineItem> items;
    OutlineItem          chap;
    chap.title = "Chapter 1";
    chap.target= "0";
    OutlineItem sec;
    sec.title = "Section 1.1";
    sec.target= "0:0";
    chap.children.append (sec);
    items.append (chap);

    bridge.setOutline (items);
    QCOMPARE (bridge.currentId (), QString ());
    // Rule 1 single child penetration: Chapter 1 is expanded
    QCOMPARE (bridge.defaultExpandedMap ().value ("0").toBool (), true);

    // Active item set on click
    bridge.itemClicked ("0", "0");
    QCOMPARE (bridge.currentId (), QString ("0"));

    // Reloading outline resets currentId and recomputes defaultExpandedMap
    bridge.setOutline (items);
    QCOMPARE (bridge.currentId (), QString ());
    QCOMPARE (bridge.defaultExpandedMap ().value ("0").toBool (), true);

    // Clear clears both
    bridge.clear ();
    QCOMPARE (bridge.currentId (), QString ());
    QVERIFY (bridge.defaultExpandedMap ().isEmpty ());
  }

  void test_scrollbar_visibility_and_interaction () {
    OutlineWidget* widget= new OutlineWidget ("目录");
    widget->resize (300, 400);
    widget->show ();
    QTest::qWait (50);

    QQuickWidget* qw= widget->quickWidget ();
    QVERIFY (qw != nullptr);
    QQuickItem* rootItem= qw->rootObject ();
    QVERIFY (rootItem != nullptr);

    QQuickItem* scrollbar= rootItem->findChild<QQuickItem*> ("scrollbar");
    QVERIFY (scrollbar != nullptr);

    // 1. 少量大纲未超出视口：滚动条隐藏
    QVector<OutlineItem> shortOutline;
    OutlineItem          i1;
    i1.title = "Chapter 1";
    i1.target= "0:1";
    OutlineItem i2;
    i2.title = "Chapter 2";
    i2.target= "0:2";
    shortOutline.append (i1);
    shortOutline.append (i2);
    widget->setOutline (shortOutline);
    QTest::qWait (50);

    QVERIFY (!scrollbar->isVisible ());

    // 2. 超出视口的大量大纲项：滚动条按需显示
    QVector<OutlineItem> longOutline;
    for (int i= 0; i < 30; ++i) {
      OutlineItem item;
      item.title = QString ("Chapter %1").arg (i + 1);
      item.target= QString ("0:%1").arg (i);
      longOutline.append (item);
    }
    widget->setOutline (longOutline);
    QTest::qWait (100);

    QQuickItem* list= rootItem->findChild<QQuickItem*> ("outlineList");
    QVERIFY (list != nullptr);

    QVERIFY (scrollbar->isVisible ());

    QQuickItem* thumb= rootItem->findChild<QQuickItem*> ("scrollbarThumb");
    QVERIFY (thumb != nullptr);
    qreal thumbH= thumb->property ("height").toReal ();
    QVERIFY (thumbH >= 24.0); // 最小高度保护

    qreal initialY= thumb->property ("y").toReal ();
    QCOMPARE (initialY, 0.0); // 顶部贴顶

    // 3. 模拟滚动列表，滑块位置同步联动
    list->setProperty ("contentY", 100.0);
    QTest::qWait (50);

    qreal scrolledY= thumb->property ("y").toReal ();
    QVERIFY (scrolledY > initialY);

    // 4. 测试翻页操作（点击滑块下方/上方）
    qreal yBeforePageDown= list->property ("contentY").toReal ();
    QMetaObject::invokeMethod (scrollbar, "pageDown");
    QTest::qWait (50);
    qreal yAfterPageDown= list->property ("contentY").toReal ();
    QVERIFY (yAfterPageDown > yBeforePageDown);

    QMetaObject::invokeMethod (scrollbar, "pageUp");
    QTest::qWait (50);
    qreal yAfterPageUp= list->property ("contentY").toReal ();
    QVERIFY (yAfterPageUp < yAfterPageDown);

    // 5. 测试滑块拖拽换算联动
    list->setProperty ("contentY", 0.0);
    QTest::qWait (50);
    QCOMPARE (thumb->property ("y").toReal (), 0.0);

    // 模拟拖动滑块 20 像素
    QMetaObject::invokeMethod (scrollbar, "scrollByThumbDelta",
                               Q_ARG (QVariant, 20.0), Q_ARG (QVariant, 0.0));
    QTest::qWait (50);
    QVERIFY (list->property ("contentY").toReal () > 0.0);
    QVERIFY (thumb->property ("y").toReal () > 0.0);

    // 6. 测试搜索过滤：匹配条目减少至视口内时，滚动条自动隐藏
    rootItem->setProperty ("searchQuery", "Chapter 10");
    QTest::qWait (100);
    QVERIFY (!scrollbar->isVisible ());

    // 清空搜索后滚动条恢复显示
    rootItem->setProperty ("searchQuery", "");
    QTest::qWait (100);
    QVERIFY (scrollbar->isVisible ());

    // 7. 全部收起/折叠或清空后自动隐藏
    widget->clear ();
    QTest::qWait (50);
    QVERIFY (!scrollbar->isVisible ());

    delete widget;
  }

  void test_resize_handle_and_width_adjust () {
    OutlineWidget* widget= new OutlineWidget ("目录");
    widget->resize (300, 400);
    widget->show ();
    QTest::qWait (50);

    QQuickWidget* qw= widget->quickWidget ();
    QVERIFY (qw != nullptr);
    QQuickItem* rootItem= qw->rootObject ();
    QVERIFY (rootItem != nullptr);

    // 验证右侧宽度调节手柄组件存在
    QQuickItem* handle= rootItem->findChild<QQuickItem*> ("resizeHandle");
    QVERIFY (handle != nullptr);
    QQuickItem* pill= rootItem->findChild<QQuickItem*> ("handlePill");
    QVERIFY (pill != nullptr);

    // 验证 bridge->adjustWidth() 信号传递
    QSignalSpy spy (widget->bridge (), &OutlineBridge::widthAdjustRequested);
    widget->bridge ()->adjustWidth (25);
    QCOMPARE (spy.count (), 1);
    QCOMPARE (spy.takeFirst ().at (0).toInt (), 25);

    delete widget;
  }

  void test_separatorAlignWidth_and_defaultWidth () {
    QCOMPARE (OutlineWidget::defaultWidth (), 290);

    QMainWindow mw;
    mw.resize (900, 600);
    QToolBar* tb= new QToolBar (&mw);
    mw.addToolBar (Qt::TopToolBarArea, tb);

    for (int i= 0; i < 7; ++i) {
      QAction* act= tb->addAction (QString ("A%1").arg (i));
      QWidget* btn= tb->widgetForAction (act);
      if (btn) btn->setFixedWidth (DpiUtils::scaled (38));
    }
    QAction* sep= tb->addSeparator ();
    tb->addAction ("B");
    tb->addAction ("I");

    mw.show ();
    QTest::qWait (50);

    int      alignedW= OutlineWidget::separatorAlignWidth (&mw, tb);
    QWidget* sepW    = tb->widgetForAction (sep);
    QVERIFY (sepW != nullptr);
    int expectedX= sepW->mapTo (&mw, QPoint (sepW->width () / 2, 0)).x ();
    QCOMPARE (alignedW, expectedX);
    QVERIFY (alignedW >= DpiUtils::scaled (220) &&
             alignedW <= DpiUtils::scaled (550));

    QWidget* central= new QWidget (&mw);
    mw.setCentralWidget (central);
    OutlineWidget* dock= new OutlineWidget ("Outline", &mw);
    mw.addDockWidget (Qt::LeftDockWidgetArea, dock);
    dock->setVisible (true);
    dock->applyDockWidth (&mw, alignedW);
    QTest::qWait (50);
    qDebug () << "alignedW=" << alignedW << "dock->width()=" << dock->width ()
              << "central->x()=" << central->x ();
    QCOMPARE (dock->width (), alignedW);

    // 工具栏隐藏或无分隔符时应返回 -1
    tb->setVisible (false);
    QCOMPARE (OutlineWidget::separatorAlignWidth (&mw, tb), -1);

    tb->setVisible (true);
    sep->setVisible (false);
    QCOMPARE (OutlineWidget::separatorAlignWidth (&mw, tb), -1);
  }

  // 6267：大纲 Dock 宿主底色（QQuickWidget 清屏色 + QDockWidget 样式表）
  // 必须随主题与工具栏一致。测试进程 tm_style_sheet 为空，
  // qt_is_dark_theme() 返回 false（浅色），故断言浅色底色 #f8f8f8。
  // 深色路径由 qml_load_test 的 isDark=true 注入覆盖。
  void test_outline_host_background_consistency () {
    QVERIFY (!qt_is_dark_theme ());

    OutlineWidget* widget= new OutlineWidget ("\xE7\x9B\xAE\xE5\xBD\x95");
    QQuickWidget*  qw    = widget->quickWidget ();
    QVERIFY (qw != nullptr);
    QVERIFY (qw->quickWindow () != nullptr);
    QCOMPARE (qw->quickWindow ()->color (), QColor ("#f8f8f8"));

    // QDockWidget 背景样式表与清屏色同色，避免加载瞬间露出旧底色
    QVERIFY (widget->styleSheet ().contains ("#f8f8f8"));
    QVERIFY (!widget->styleSheet ().contains ("#f3f3f3"));

    // PDF 工具栏 objectName 为 pdfToolBar，浅色主题样式表按该名绑定 #f8f8f8
    PdfToolBar* toolBar= new PdfToolBar ("pdf toolbar");
    QCOMPARE (toolBar->objectName (), QString ("pdfToolBar"));
    delete toolBar;
    delete widget;
  }
};

#ifdef QTTEXMACS
QTEST_MAIN (TestOutlineWidget)
#else
int
main () {
  return 0;
}
#endif

#include "qt_outline_widget_test.moc"
