///|
/// CLI demo: `moon run cmd/main`
fn main {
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
  let issues = @guard.check(text, ["陈拾", "简老", "阿棠"], [
    "测试违禁词",
  ])
  println(@guard.report_markdown(issues))
  println(@guard.report_json(issues))
}
