
/******************************************************************************
 * MODULE     : qt_chat_model.cpp
 * DESCRIPTION: LLM 聊天的模型清单数据类型与加载器
 * COPYRIGHT  : (C) 2026 Mogan STEM
 ******************************************************************************
 * This software falls under the GNU general public license version 3 or later.
 * It comes WITHOUT ANY WARRANTY WHATSOEVER. For details, see the file LICENSE
 * in the root directory or <http://www.gnu.org/licenses/gpl-3.0.html>.
 ******************************************************************************/

#include "qt_chat_model.hpp"

#include "file.hpp"
#include "qt_utilities.hpp"
#include "sys_utils.hpp"
#include "tm_url.hpp"

#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QJsonValue>

using namespace moebius;

namespace {

/**
 * @brief 读取 JSON 对象的字符串字段。
 * @return 字段值；缺失或非字符串时返回缺省值 fallback
 */
string
json_string_field (const QJsonObject& obj, const char* key,
                   const string& fallback) {
  QJsonValue v= obj.value (QLatin1String (key));
  if (!v.isString ()) return fallback;
  return from_qstring_utf8 (v.toString ());
}

/**
 * @brief 读取 JSON 对象的布尔字段（接受 bool 或 0/1 数字）。
 * @return 字段值；缺失或类型不符时返回缺省值 fallback
 */
bool
json_bool_field (const QJsonObject& obj, const char* key, bool fallback) {
  QJsonValue v= obj.value (QLatin1String (key));
  if (v.isBool ()) return v.toBool ();
  if (v.isDouble ()) return v.toDouble () != 0;
  return fallback;
}

/**
 * @brief 从 JSON 条目构造 ChatModelInfo（缺省规则见任务契约）。
 * @param key 条目键（新格式 = model 字段；旧格式 = 顶层键）
 */
ChatModelInfo
info_from_entry (const string& key, const QJsonObject& entry) {
  ChatModelInfo info;
  info.key           = key;
  info.name          = json_string_field (entry, "name", key);
  info.icon          = json_string_field (entry, "icon", "");
  info.description   = json_string_field (entry, "description", "");
  info.dscColor      = json_string_field (entry, "dsc_color", "orange");
  info.allowThinking = json_bool_field (entry, "allow_thinking", true);
  info.allowSearch   = json_bool_field (entry, "allow_search", true);
  info.baseUrl       = json_string_field (entry, "base_url", "");
  info.thinkingEffort= chat_normalize_thinking_effort (
      json_string_field (entry, "thinking_effort", "medium"));
  return info;
}

/**
 * @brief 解析默认 key：显式 default 在清单内用之，否则取第一个条目。
 */
string
resolve_default_key (const QList<ChatModelInfo>& models,
                     const string&               explicitDefault) {
  // string::operator== 非 const，按值迭代才能比较（lolly 既有行为）
  for (ChatModelInfo info : models) {
    if (info.key == explicitDefault) return explicitDefault;
  }
  return models.isEmpty () ? string () : models.first ().key;
}

/// 清单文件在安装树中的相对路径（HOME/PATH 根目录之后的部分）
constexpr const char* kMenuRelPath = "plugins/llm/data/liii_llm_menu.json";
constexpr const char* kKimiModelKey= "kimi-k3.1-pro";

} // namespace

bool
chat_model_parse_list (const string& jsonText, QList<ChatModelInfo>& outModels,
                       string& outDefaultKey, string* outTranslateKey) {
  string text=
      jsonText; // string::begin() 非 const，拷贝后使用（lolly 既有行为）
  QJsonParseError parseError;
  QJsonDocument   doc= QJsonDocument::fromJson (
      QByteArray (text.begin (), N (text)), &parseError);
  if (parseError.error != QJsonParseError::NoError || !doc.isObject ())
    return false;

  QJsonObject          root= doc.object ();
  QList<ChatModelInfo> models;
  string               explicitDefault;
  string               explicitTranslate;

  if (root.contains (QLatin1String ("models"))) {
    // 新格式：models 必须是数组（数组保序，即菜单展示顺序）
    QJsonValue modelsValue= root.value (QLatin1String ("models"));
    if (!modelsValue.isArray ()) return false;
    for (const QJsonValue& v : modelsValue.toArray ()) {
      if (!v.isObject ()) continue;
      QJsonObject entry= v.toObject ();
      string      key  = json_string_field (entry, "model", "");
      if (is_empty (key)) continue; // 无 model 字段的条目无效，跳过
      if (!json_bool_field (entry, "enable", true)) continue;
      models.append (info_from_entry (key, entry));
    }
    explicitDefault  = json_string_field (root, "default", "");
    explicitTranslate= json_string_field (root, "translate_model", "");
  }
  else {
    // 旧格式：顶层键即条目 key；名为 default 的条目指定默认 key
    for (const QString& k : root.keys ()) {
      QJsonValue v= root.value (k);
      if (!v.isObject ()) continue;
      QJsonObject entry= v.toObject ();
      if (k == QLatin1String ("default")) {
        explicitDefault= json_string_field (entry, "model", "");
        continue;
      }
      if (!json_bool_field (entry, "enable", true)) continue;
      models.append (info_from_entry (from_qstring_utf8 (k), entry));
    }
  }

  if (models.isEmpty ()) return false;
  outModels    = models;
  outDefaultKey= resolve_default_key (models, explicitDefault);
  if (outTranslateKey) *outTranslateKey= explicitTranslate;
  return true;
}

ChatModelStore::ChatModelStore () {
  const char* roots[]= {"TEXMACS_HOME_PATH", "TEXMACS_PATH"};
  for (const char* envVar : roots) {
    string root= get_env (envVar);
    if (is_empty (root)) continue;
    url    u= url_system (root, kMenuRelPath);
    string content;
    // load_string 对缺失文件也会打日志，先挡一层
    if (!exists (u) || load_string (u, content, false)) continue;
    string translateRaw;
    if (chat_model_parse_list (content, models_, defaultKey_, &translateRaw)) {
      // translate_model 缺失或不在清单内时回退默认模型
      translateKey_= (!is_empty (translateRaw) && contains (translateRaw))
                         ? translateRaw
                         : defaultKey_;
      return;
    }
  }

  // 旧别名 Kimi-VLM 在插件中仍映射到 K3，兜底时也要发送真实模型 ID。
  ChatModelInfo fallback;
  fallback.key    = kKimiModelKey;
  fallback.name   = "K3.1 Pro";
  fallback.icon   = "kimi";
  fallback.baseUrl= "/api/v1/ai/kimi/chat";
  models_.append (fallback);
  defaultKey_  = fallback.key;
  translateKey_= fallback.key;
}

string
chat_normalize_thinking_effort (const string& effort) {
  // string::operator== 非 const，拷贝后比较（lolly 既有行为）
  string e= effort;
  if (e == "low" || e == "medium" || e == "high") return e;
  return "medium";
}

bool
ChatModelStore::contains (const string& key) const {
  for (ChatModelInfo info : models_) {
    if (info.key == key) return true;
  }
  return false;
}

string
ChatModelStore::resolveSessionKey (string key) const {
  if (contains (key)) return key;
  if ((key == "kimi-k3" || key == "Kimi-VLM") && contains (kKimiModelKey))
    return kKimiModelKey;
  return defaultKey_;
}

ChatModelInfo
ChatModelStore::find (const string& key) const {
  for (ChatModelInfo info : models_) {
    if (info.key == key) return info;
  }
  ChatModelInfo fallback; // 找不到：以 key 兜底构造的 Info
  fallback.key = key;
  fallback.name= key;
  return fallback;
}
