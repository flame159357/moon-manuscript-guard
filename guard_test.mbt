///|
fn kinds(issues : Array[@moon_manuscript_guard.Issue]) -> Array[String] {
  issues.map(fn(i) { i.kind })
}

///|
test "demo manuscript hits all five rules" {
  let text =
    #|第1章 落尘
    #|陈拾蹲在废墟边，数着手里的配额票。“还剩多少？”简老问。
    #|阿棠从巷口跑来，怀里抱着一本《旧地图。
    #|
    #|第2章 借光
    #|陈什把油灯吹灭，屋里只剩萤火虫的光。
    #|陈拾把油灯吹灭，屋里只剩萤火虫的光。
    #|
    #|第4章 举荐
    #|县吏递上文书，乡邻都围了过来。这一章里混进了一个测试违禁词，看看能不能被定位。
  let issues = @moon_manuscript_guard.check(
    text,
    ["陈拾", "简老", "阿棠"],
    ["测试违禁词"],
  )
  let ks = kinds(issues)
  assert_true(ks.contains("章节跳号"))
  assert_true(ks.contains("疑似近重复"))
  assert_true(ks.contains("人物名疑似错写"))
  assert_true(ks.contains("词表命中"))
  assert_true(ks.contains("标点不配对"))
}

///|
test "clean manuscript has no issues" {
  let text = "第1章 开始\n陈拾推开门。“走吧。”简老说。\n\n第2章 出发\n阿棠背起包袱，跟了上去。\n"
  let issues = @moon_manuscript_guard.check(
    text,
    ["陈拾", "简老", "阿棠"],
    [],
  )
  assert_eq(issues.length(), 0)
}

///|
test "exact duplicate paragraph" {
  let text = "他把油灯吹灭，屋里只剩萤火虫的光。\n他把油灯吹灭，屋里只剩萤火虫的光。\n"
  let issues = @moon_manuscript_guard.check(text, [], [])
  assert_true(kinds(issues).contains("段落重复"))
}

///|
test "edit distance" {
  assert_eq(
    @moon_manuscript_guard.edit_distance(
      "陈拾".to_array(),
      "陈什".to_array(),
    ),
    1,
  )
  assert_eq(
    @moon_manuscript_guard.edit_distance("abc".to_array(), "abc".to_array()),
    0,
  )
}

///|
test "reports" {
  let issues = @moon_manuscript_guard.check("第1章\n第3章\n", [], [])
  assert_true(
    @moon_manuscript_guard.report_markdown(issues).contains("章节跳号"),
  )
  assert_true(@moon_manuscript_guard.report_json(issues).contains("\"line\":0"))
}
