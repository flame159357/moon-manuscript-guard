/// MoonManuscriptGuard: deterministic consistency checks for Chinese
/// web-novel / short-drama manuscripts. No LLM calls; results are
/// reproducible and every rule is covered by unit tests.

///|
/// One finding. `line` is 1-based; 0 means "whole manuscript".
#derive(Debug)
pub struct Issue {
  kind : String
  line : Int32
  message : String
}

///|
fn lines_of(text : String) -> Array[String] {
  text.split("\n").map(fn(s) { s.to_owned() }).to_array()
}

///|
fn is_digit(c : Char) -> Bool {
  c >= '0' && c <= '9'
}

///|
/// Chapter numbers in order of appearance, e.g. 第12章 -> 12.
fn chapter_numbers(text : String) -> Array[Int32] {
  let chars = text.to_array()
  let result : Array[Int32] = []
  let mut i = 0
  while i < chars.length() {
    if chars[i] == '第' {
      let mut j = i + 1
      let mut num = 0
      let mut digits = 0
      while j < chars.length() && is_digit(chars[j]) {
        num = num * 10 + (chars[j].to_int() - '0'.to_int())
        digits += 1
        j += 1
      }
      if digits > 0 && j < chars.length() && chars[j] == '章' {
        result.push(num)
        i = j
      }
    }
    i += 1
  }
  result
}

///|
fn check_chapters(text : String, issues : Array[Issue]) -> Unit {
  let chapters = chapter_numbers(text)
  for i in 1..<chapters.length() {
    if chapters[i] != chapters[i - 1] + 1 {
      issues.push({
        kind: "章节跳号",
        line: 0,
        message: "第" +
        chapters[i - 1].to_string() +
        "章之后直接跳到第" +
        chapters[i].to_string() +
        "章",
      })
    }
  }
}

///|
fn is_ignored_punct(c : Char) -> Bool {
  let punct = " \t，。！？、；：“”‘’《》「」『』（）,.!?;:\"'()".to_array()
  for p in punct {
    if c == p {
      return true
    }
  }
  false
}

///|
fn normalize(line : String) -> Array[Char] {
  let result : Array[Char] = []
  for c in line.to_array() {
    if !is_ignored_punct(c) {
      result.push(c)
    }
  }
  result
}

///|
/// Levenshtein distance over characters.
pub fn edit_distance(a : Array[Char], b : Array[Char]) -> Int32 {
  let m = a.length()
  let n = b.length()
  let mut prev = Array::make(n + 1, 0)
  for j in 0..<(n + 1) {
    prev[j] = j
  }
  for i in 1..<(m + 1) {
    let cur = Array::make(n + 1, 0)
    cur[0] = i
    for j in 1..<(n + 1) {
      let cost = if a[i - 1] == b[j - 1] { 0 } else { 1 }
      let mut best = prev[j] + 1
      if cur[j - 1] + 1 < best {
        best = cur[j - 1] + 1
      }
      if prev[j - 1] + cost < best {
        best = prev[j - 1] + cost
      }
      cur[j] = best
    }
    prev = cur
  }
  prev[n]
}

///|
fn chars_equal(a : Array[Char], b : Array[Char]) -> Bool {
  if a.length() != b.length() {
    return false
  }
  for i in 0..<a.length() {
    if a[i] != b[i] {
      return false
    }
  }
  true
}

///|
fn check_duplicates(lines : Array[String], issues : Array[Issue]) -> Unit {
  let seen : Array[(Array[Char], Int32)] = []
  for i in 0..<lines.length() {
    let norm = normalize(lines[i])
    if norm.length() >= 8 {
      let mut reported = false
      for entry in seen {
        if !reported {
          let (prev, prev_line) = entry
          if chars_equal(prev, norm) {
            issues.push({
              kind: "段落重复",
              line: i + 1,
              message: "第" +
              (prev_line + 1).to_string() +
              "行与第" +
              (i + 1).to_string() +
              "行内容完全重复",
            })
            reported = true
          } else if norm.length() - prev.length() <= 2 &&
            prev.length() - norm.length() <= 2 &&
            edit_distance(prev, norm) <= 2 {
            issues.push({
              kind: "疑似近重复",
              line: i + 1,
              message: "第" +
              (prev_line + 1).to_string() +
              "行与第" +
              (i + 1).to_string() +
              "行只差" +
              edit_distance(prev, norm).to_string() +
              "个字，可能是复制后改了一半",
            })
            reported = true
          }
        }
      }
      if !reported {
        seen.push((norm, i))
      }
    }
  }
}

///|
fn check_names(
  text : String,
  names : Array[String],
  issues : Array[Issue],
) -> Unit {
  let chars = text.to_array()
  let found : Array[String] = []
  for name in names {
    let name_chars = name.to_array()
    let len = name_chars.length()
    if len >= 2 {
      for i in 0..<(chars.length() - len + 1) {
        if chars[i] == name_chars[0] {
          let cand = chars[i:i + len].to_owned()
          if !chars_equal(cand, name_chars) &&
            edit_distance(cand, name_chars) == 1 {
            let cand_str = String::from_array(cand)
            let mut already = false
            for f in found {
              if f == cand_str {
                already = true
              }
            }
            if !already {
              found.push(cand_str)
              let mut line = 1
              for k in 0..<i {
                if chars[k] == '\n' {
                  line += 1
                }
              }
              issues.push({
                kind: "人物名疑似错写",
                line,
                message: "出现「" +
                cand_str +
                "」，和人物表里的「" +
                name +
                "」只差一个字",
              })
            }
          }
        }
      }
    }
  }
}

///|
fn check_words(
  lines : Array[String],
  words : Array[String],
  issues : Array[Issue],
) -> Unit {
  for word in words {
    if word.length() > 0 {
      for i in 0..<lines.length() {
        if lines[i].contains(word) {
          issues.push({
            kind: "词表命中",
            line: i + 1,
            message: "命中自定义词「" + word + "」",
          })
        }
      }
    }
  }
}

///|
fn count_char(chars : Array[Char], target : Char) -> Int32 {
  let mut n = 0
  for c in chars {
    if c == target {
      n += 1
    }
  }
  n
}

///|
fn check_punctuation(text : String, issues : Array[Issue]) -> Unit {
  let chars = text.to_array()
  let pairs : Array[(Char, Char, String)] = [
    ('“', '”', "中文双引号"),
    ('《', '》', "书名号"),
    ('（', '）', "中文括号"),
    ('「', '」', "直角引号"),
  ]
  for pair in pairs {
    let (open, close, label) = pair
    let a = count_char(chars, open)
    let b = count_char(chars, close)
    if a != b {
      issues.push({
        kind: "标点不配对",
        line: 0,
        message: label +
        "：左符号" +
        a.to_string() +
        "个，右符号" +
        b.to_string() +
        "个",
      })
    }
  }
}

///|
/// Run all checks. `names` is the character roster, `words` a
/// user-supplied word list (the library ships no built-in list).
pub fn check(
  text : String,
  names : Array[String],
  words : Array[String],
) -> Array[Issue] {
  let issues : Array[Issue] = []
  let lines = lines_of(text)
  check_chapters(text, issues)
  check_duplicates(lines, issues)
  check_names(text, names, issues)
  check_words(lines, words, issues)
  check_punctuation(text, issues)
  issues
}

///|
pub fn report_markdown(issues : Array[Issue]) -> String {
  if issues.length() == 0 {
    return "✅ 没抓到问题，这稿子干净。\n"
  }
  let mut out = "抓到 " + issues.length().to_string() + " 处问题：\n"
  for issue in issues {
    out = out +
      "- [" +
      issue.kind +
      "] 第" +
      issue.line.to_string() +
      "行：" +
      issue.message +
      "\n"
  }
  out
}

///|
fn json_escape(s : String) -> String {
  let mut out = ""
  for c in s.to_array() {
    if c == '"' {
      out = out + "\\\""
    } else if c == '\\' {
      out = out + "\\\\"
    } else if c == '\n' {
      out = out + "\\n"
    } else {
      out = out + c.to_string()
    }
  }
  out
}

///|
pub fn report_json(issues : Array[Issue]) -> String {
  let mut out = "["
  for i in 0..<issues.length() {
    if i > 0 {
      out = out + ","
    }
    let issue = issues[i]
    out = out +
      "{\"kind\":\"" +
      json_escape(issue.kind) +
      "\",\"line\":" +
      issue.line.to_string() +
      ",\"message\":\"" +
      json_escape(issue.message) +
      "\"}"
  }
  out + "]"
}
