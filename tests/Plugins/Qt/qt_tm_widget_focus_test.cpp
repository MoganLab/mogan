/******************************************************************************
 * MODULE     : qt_tm_widget_focus_test.cpp
 * DESCRIPTION: Tests for AI sidebar focus restoration logic
 * COPYRIGHT  : (C) 2026 Mogan STEM
 ******************************************************************************/

#include "Qt/QTMMenuHelper.hpp"
#include "Qt/qt_tm_widget.hpp"
#include "base.hpp"
#include <QDockWidget>
#include <QMenu>
#include <QPushButton>
#include <QtTest/QtTest>

class TestQtTmWidgetFocus : public QObject {
  Q_OBJECT

private slots:
  void init () { init_lolly (); }
  void cleanup () { cleanup_qt_top_level_widgets (); }

  void
  test_should_restore_when_sidebar_visible_focus_inside_and_click_outside () {
    QVERIFY (qt_tm_widget_rep::shouldRestoreDocumentFocusOnMousePress (
        true, true, false));
  }

  // 真值表穷举 8 种组合，覆盖其余全部场景
  void test_full_truth_table () {
    for (int mask= 0; mask < 8; ++mask) {
      bool visible = (mask & 1) != 0;
      bool focusIn = (mask & 2) != 0;
      bool clickIn = (mask & 4) != 0;
      bool expected= visible && focusIn && !clickIn;
      QCOMPARE (qt_tm_widget_rep::shouldRestoreDocumentFocusOnMousePress (
                    visible, focusIn, clickIn),
                expected);
    }
  }

  void test_deleted_context_menu_origin_is_not_dereferenced () {
    QDockWidget dock ("AI Chat Sidebar");
    QWidget*    messageEditor= new QWidget (&dock);
    QMenu       contextMenu;
    contextMenu.setProperty (
        "texmacsPopupOrigin",
        QVariant::fromValue (QPointer<QWidget> (messageEditor)));

    delete messageEditor;

    QVERIFY (contextMenu.property ("texmacsPopupOrigin")
                 .value<QPointer<QWidget>> ()
                 .isNull ());
    QVERIFY (!qt_tm_widget_rep::isWidgetInSidebar (&dock, &contextMenu));
  }

  void test_context_menu_origin_determines_sidebar_ownership () {
    QWidget     parent;
    QDockWidget dock ("AI Chat Sidebar", &parent);
    QPushButton messageEditor ("Message", &dock);
    QPushButton mainEditor ("Document", &parent);
    QMenu       contextMenu;
    QMenu       documentContextMenu;
    QMenu       mainMenu;

    contextMenu.setProperty (
        "texmacsPopupOrigin",
        QVariant::fromValue (QPointer<QWidget> (&messageEditor)));
    documentContextMenu.setProperty (
        "texmacsPopupOrigin",
        QVariant::fromValue (QPointer<QWidget> (&mainEditor)));

    QVERIFY (qt_tm_widget_rep::isWidgetInSidebar (&dock, &contextMenu));
    QVERIFY (
        !qt_tm_widget_rep::isWidgetInSidebar (&dock, &documentContextMenu));
    QVERIFY (!qt_tm_widget_rep::isWidgetInSidebar (&dock, &mainMenu));
  }

  void test_copy_to_submenu_follows_current_popup_origin () {
    QDockWidget dock;
    QWidget     message (&dock), document;
    QMenu       root, formats;
    root.addMenu (&formats); // 独立子菜单，无通往 root 的 QObject 父链
    QVERIFY (!formats.parentWidget ());
    qt_set_popup_origin (&root, &message);
    QVERIFY (qt_tm_widget_rep::isWidgetInSidebar (&dock, &formats));
    qt_set_popup_origin (&root, &document);
    QVERIFY (!qt_tm_widget_rep::isWidgetInSidebar (&dock, &formats));
    qt_set_popup_origin (&root, &message);
    QVERIFY (qt_tm_widget_rep::isWidgetInSidebar (&dock, &formats));
  }

  void test_widget_hierarchy_and_popup_protection () {
    QWidget     parent;
    QDockWidget dock ("AI Chat Sidebar", &parent);
    QPushButton childBtn ("Send", &dock);
    QPushButton outsideBtn ("ToolButton", &parent);
    QMenu       popupMenu (&childBtn);

    QVERIFY (qt_tm_widget_rep::isWidgetInSidebar (&dock, &childBtn));
    QVERIFY (!qt_tm_widget_rep::isWidgetInSidebar (&dock, &outsideBtn));
    QVERIFY (qt_tm_widget_rep::isWidgetInSidebar (&dock, &popupMenu));
    QVERIFY (!qt_tm_widget_rep::isWidgetInSidebar (&dock, &parent));
  }
};

QTEST_MAIN (TestQtTmWidgetFocus)
#include "qt_tm_widget_focus_test.moc"
