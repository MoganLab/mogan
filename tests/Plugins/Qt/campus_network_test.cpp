/******************************************************************************
 * MODULE     : campus_network_test.cpp
 * DESCRIPTION: Tests for campus network and privilege detection and display
 *logic COPYRIGHT  : (C) 2026 Mogan STEM
 ******************************************************************************/

#include "Qt/qt_tm_widget.hpp"
#include "base.hpp"
#include <QtCore/QJsonDocument>
#include <QtCore/QJsonObject>
#include <QtTest/QtTest>

class TestCampusNetwork : public QObject {
  Q_OBJECT

private slots:
  void init () { init_lolly (); }

  void test_parse_campus_email () {
    const char* jsonStr= R"({
      "id": 10086,
      "username": "张三",
      "email": "zhangsan@tsinghua.edu.cn",
      "campus": {
        "in_campus": true,
        "match_type": "EMAIL",
        "institution_id": 10000,
        "institution_name": "清华大学",
        "expire_time": "2027-07-01 00:00:00"
      }
    })";

    QJsonDocument doc = QJsonDocument::fromJson (jsonStr);
    QJsonObject   data= doc.object ();

    CampusInfo info= qt_tm_widget_rep::parseCampusInfo (data);
    QVERIFY (info.inCampus);
    QCOMPARE (info.matchType, QString ("EMAIL"));
    QCOMPARE (info.institutionId, 10000);
    QCOMPARE (info.institutionName, QString::fromUtf8 ("清华大学"));
    QCOMPARE (info.expireTime, QString ("2027-07-01 00:00:00"));
  }

  void test_parse_campus_ip () {
    const char* jsonStr= R"({
      "campus": {
        "in_campus": true,
        "match_type": "IP",
        "institution_id": 10001,
        "institution_name": "北京大学",
        "expire_time": "2026-12-31 23:59:59"
      }
    })";

    QJsonDocument doc = QJsonDocument::fromJson (jsonStr);
    QJsonObject   data= doc.object ();

    CampusInfo info= qt_tm_widget_rep::parseCampusInfo (data);
    QVERIFY (info.inCampus);
    QCOMPARE (info.matchType, QString ("IP"));
    QCOMPARE (info.institutionId, 10001);
    QCOMPARE (info.institutionName, QString::fromUtf8 ("北京大学"));
    QCOMPARE (info.expireTime, QString ("2026-12-31 23:59:59"));
  }

  void test_parse_campus_not_in_campus () {
    const char* jsonStr= R"({
      "campus": {
        "in_campus": false,
        "match_type": null,
        "institution_id": null,
        "institution_name": null,
        "expire_time": null
      }
    })";

    QJsonDocument doc = QJsonDocument::fromJson (jsonStr);
    QJsonObject   data= doc.object ();

    CampusInfo info= qt_tm_widget_rep::parseCampusInfo (data);
    QVERIFY (!info.inCampus);
    QVERIFY (info.institutionName.isEmpty ());
    QVERIFY (info.expireTime.isEmpty ());
  }

  void test_format_campus_expire_text () {
    QCOMPARE (qt_tm_widget_rep::formatCampusExpireText (""), QString (""));

    QString text=
        qt_tm_widget_rep::formatCampusExpireText ("2027-07-01 00:00:00");
    QVERIFY (text.contains ("2027-07-01 00:00:00"));
  }

  void test_format_campus_privilege_text () {
    // 未命中校园特权：不显示任何特殊文本
    QCOMPARE (qt_tm_widget_rep::formatCampusPrivilegeText (false, "EMAIL",
                                                           "清华大学"),
              QString (""));
    QCOMPARE (
        qt_tm_widget_rep::formatCampusPrivilegeText (false, "IP", "清华大学"),
        QString (""));

    // 邮箱认证且包含高校名
    QString emailWithInst= qt_tm_widget_rep::formatCampusPrivilegeText (
        true, "EMAIL", QString::fromUtf8 ("清华大学"));
    QVERIFY (!emailWithInst.isEmpty ());
    QVERIFY (emailWithInst.contains (QString::fromUtf8 ("清华大学")));

    // 邮箱认证无高校名
    QString emailWithoutInst=
        qt_tm_widget_rep::formatCampusPrivilegeText (true, "EMAIL", "");
    QVERIFY (!emailWithoutInst.isEmpty ());

    // 校园网 IP 认证且包含高校名
    QString ipWithInst= qt_tm_widget_rep::formatCampusPrivilegeText (
        true, "IP", QString::fromUtf8 ("清华大学"));
    QVERIFY (!ipWithInst.isEmpty ());
    QVERIFY (ipWithInst.contains (QString::fromUtf8 ("清华大学")));

    // 校园网 IP 认证无高校名
    QString ipWithoutInst=
        qt_tm_widget_rep::formatCampusPrivilegeText (true, "IP", "");
    QVERIFY (!ipWithoutInst.isEmpty ());
  }
};

QTEST_MAIN (TestCampusNetwork)
#include "campus_network_test.moc"
