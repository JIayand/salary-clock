import SwiftUI
import UniformTypeIdentifiers

struct WorkAssessmentReportDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.html] }
    var html: String
    init(html: String) { self.html = html }
    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents, let value = String(data: data, encoding: .utf8) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        html = value
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(html.utf8))
    }
}

struct WorkAssessmentView: View {
    @EnvironmentObject private var model: SalaryClockModel
    @State private var showingExporter = false
    @State private var exportMessage: String?
    @State private var showingCompletenessDetails = false

    private var profile: WorkAssessmentProfile { model.workAssessment }
    private var result: WorkAssessmentScore {
        WorkAssessmentCalculator.evaluate(profile: profile, settings: model.settings)
    }

    private var fieldColumns: [GridItem] {
        [GridItem(.flexible(minimum: 0), spacing: 12), GridItem(.flexible(minimum: 0), spacing: 12)]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            SettingsCard(title: "当前工作综合评分", subtitle: "", icon: "chart.bar.xaxis.ascending") {
                HStack(alignment: .center, spacing: 16) {
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Text(NumericFormatting.number(result.total, fractionDigits: 2))
                                .font(.system(size: 40, weight: .bold, design: .rounded).monospacedDigit())
                            Text("/ 100").font(.system(size: 12)).foregroundStyle(.secondary)
                        }
                        Text(result.grade).font(.system(size: 14, weight: .semibold)).foregroundStyle(scoreColor)
                        Text(result.summary).font(.system(size: 11)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 8)
                    Image(systemName: "chart.pie.fill").font(.system(size: 34)).foregroundStyle(scoreColor)
                }
                Divider()
                LazyVGrid(columns: fieldColumns, alignment: .leading, spacing: 12) {
                    metric("有效折算时薪", NumericFormatting.currency(result.effectiveHourlyValue, fractionDigits: 2))
                    metric("预计年工作日", "\(NumericFormatting.number(result.annualWorkdays, fractionDigits: 0)) 天")
                    metric("年度投入时间", "\(NumericFormatting.number(result.annualCommittedHours, fractionDigits: 0)) 小时")
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("资料完善度").font(.system(size: 10)).foregroundStyle(.secondary)
                            Spacer()
                            Text("\(NumericFormatting.number(result.dataCompleteness, fractionDigits: 0))%")
                                .font(.system(size: 11, weight: .semibold, design: .rounded).monospacedDigit())
                        }
                        ProgressView(value: result.dataCompleteness, total: 100)
                        Button(showingCompletenessDetails ? "收起待完善项" : "查看待完善项（\(result.completenessGroups.reduce(0) { $0 + $1.missingItems.count })）") {
                            showingCompletenessDetails.toggle()
                        }
                        .font(.system(size: 10, weight: .medium)).buttonStyle(.plain).foregroundStyle(Color.accentColor)
                        if showingCompletenessDetails {
                            VStack(alignment: .leading, spacing: 8) {
                                ForEach(result.completenessGroups) { group in
                                    VStack(alignment: .leading, spacing: 3) {
                                        HStack {
                                            Text(group.title).font(.system(size: 10, weight: .semibold))
                                            Spacer()
                                            Text("\(group.completedCount)/\(group.totalCount)").font(.system(size: 9, design: .rounded)).foregroundStyle(.secondary)
                                        }
                                        if !group.missingItems.isEmpty {
                                            Text("待确认：" + group.missingItems.joined(separator: "、"))
                                                .font(.system(size: 9)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                                        } else {
                                            Text("本项已完善").font(.system(size: 9)).foregroundStyle(.green)
                                        }
                                    }
                                }
                            }
                            .padding(.top, 3)
                        }
                    }
                    .padding(10).background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 10))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            SettingsCard(title: "个人背景与市场参考", subtitle: "个人背景、学历、经验、岗位和行业均纳入职业发展评分；参考年薪纳入薪酬回报。", icon: "person.text.rectangle") {
                LazyVGrid(columns: fieldColumns, alignment: .leading, spacing: 12) {
                    numericRow("年龄", value: intBinding(\.age), suffix: "岁", range: 16...80)
                    enumPicker("最高学历", key: "education", value: binding(\.education), options: WorkEducation.allCases)
                    enumPicker("院校层次", key: "schoolTier", value: binding(\.schoolTier), options: WorkSchoolTier.allCases)
                    enumPicker("学习形式", key: "educationForm", value: binding(\.educationForm), options: WorkEducationForm.allCases)
                    numericRow("工作年限", value: binding(\.totalExperienceYears), suffix: "年", range: 0...60)
                    numericRow("本公司年限", value: binding(\.currentTenureYears), suffix: "年", range: 0...60)
                    enumPicker("岗位级别", key: "roleLevel", value: binding(\.roleLevel), options: WorkRoleLevel.allCases)
                    textRow("行业", value: binding(\.industry), placeholder: "如：软件 / 教育信息化")
                    numericRow("同城同岗参考年薪", value: binding(\.referenceAnnualSalary), suffix: "元/年", range: 0...10_000_000)
                }
                Text("本页每项资料均参与至少一个评分维度；调整后综合分自动重算。")
                    .font(.system(size: 10)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            SettingsCard(title: "城市与居住成本", subtitle: "", icon: "location") {
                LazyVGrid(columns: fieldColumns, alignment: .leading, spacing: 12) {
                    textRow("工作城市", value: binding(\.workCity), placeholder: "如：上海")
                    enumPicker("城市层级", key: "cityTier", value: binding(\.cityTier), options: WorkCityTier.allCases)
                    numericRow("月住房支出", value: binding(\.monthlyHousingCost), suffix: "元", range: 0...200_000, onCommit: { model.workAssessment.monthlyHousingCostEntered = true })
                    numericRow("月住房补贴", value: binding(\.monthlyHousingSubsidy), suffix: "元", range: 0...100_000)
                }
                assessmentToggleRow("家乡就业", key: "isHometown", subtitle: "工作城市是否为家乡", isOn: binding(\.isHometown))
                Text("住房支出允许填写 0 元；输入框失焦后会确认该项已填写。")
                    .font(.system(size: 10)).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            SettingsCard(title: "工作时间与通勤", subtitle: "", icon: "clock") {
                LazyVGrid(columns: fieldColumns, alignment: .leading, spacing: 12) {
                    readonlyField("当前月薪", NumericFormatting.currency(model.settings.monthlySalary, fractionDigits: 0))
                    readonlyField("年终奖", NumericFormatting.currency(model.settings.yearEndBonus, fractionDigits: 0))
                    readonlyField("每周计划工作日", "\(model.settings.workdays.count) 天")
                    numericRow("每日往返通勤", value: binding(\.commuteMinutesPerDay), suffix: "分钟", range: 0...600)
                    numericRow("每周居家办公", value: binding(\.workFromHomeDaysPerWeek), suffix: "天", range: 0...7)
                    numericRow("每年带薪年假", value: binding(\.annualLeaveDays), suffix: "天", range: 0...60)
                    numericRow("每年带薪病假", value: binding(\.paidSickLeaveDays), suffix: "天", range: 0...60)
                    numericRow("每周加班", value: binding(\.weeklyOvertimeHours), suffix: "小时", range: 0...100)
                    numericRow("每周待命", value: binding(\.weeklyStandbyHours), suffix: "小时", range: 0...100)
                }
            }

            SettingsCard(title: "公司福利", subtitle: "", icon: "gift") {
                VStack(alignment: .leading, spacing: 12) {
                    assessmentToggleRow("公司提供班车", key: "shuttleProvided", subtitle: "班车节省金额与额外耗时分别计算", isOn: binding(\.shuttleProvided))
                    if profile.shuttleProvided {
                        LazyVGrid(columns: fieldColumns, alignment: .leading, spacing: 12) {
                            numericRow("每月节省交通费", value: binding(\.shuttleMonthlySavings), suffix: "元", range: 0...20_000)
                            numericRow("每天额外耗时", value: binding(\.shuttleExtraCommuteMinutes), suffix: "分钟", range: 0...300)
                        }
                    }
                    Divider()
                    assessmentToggleRow("公司提供食堂", key: "cafeteriaProvided", subtitle: "按实际节省餐费折算福利价值", isOn: binding(\.cafeteriaProvided))
                    if profile.cafeteriaProvided {
                        LazyVGrid(columns: fieldColumns, alignment: .leading, spacing: 12) {
                            numericRow("每个工作日节省餐费", value: binding(\.mealSavingsPerWorkday), suffix: "元", range: 0...500)
                        }
                    }
                }
            }

            SettingsCard(title: "劳动合同与稳定保障", subtitle: "公司类型、合同类型、岗位稳定性、社保公积金及工资发放评价共同参与稳定保障评分。", icon: "building.2") {
                LazyVGrid(columns: fieldColumns, alignment: .leading, spacing: 12) {
                    enumPicker("公司类型", key: "companyType", value: binding(\.companyType), options: WorkCompanyType.allCases)
                    enumPicker("合同类型", key: "contractType", value: binding(\.contractType), options: WorkContractType.allCases)
                }
                Divider()
                LazyVGrid(columns: fieldColumns, alignment: .leading, spacing: 14) {
                    ratingRow("岗位 / 业务稳定性", key: "stabilityRating", value: binding(\.stabilityRating), low: "变动频繁", high: "稳定")
                    ratingRow("社保 / 公积金合规", key: "socialInsuranceCompliant", value: binding(\.socialInsuranceCompliant), low: "缴纳不规范", high: "足额合规")
                    ratingRow("工资按时足额发放", key: "wagePaymentReliability", value: binding(\.wagePaymentReliability), low: "有拖欠风险", high: "按时足额")
                }
            }

            SettingsCard(title: "工作体验与职业发展", subtitle: "", icon: "person.3") {
                LazyVGrid(columns: fieldColumns, alignment: .leading, spacing: 14) {
                    ratingRow("领导 / 管理方式", key: "managerRating", value: binding(\.managerRating), low: "冲突较多", high: "支持度高")
                    ratingRow("同事 / 团队氛围", key: "teamRating", value: binding(\.teamRating), low: "协作困难", high: "配合默契")
                    ratingRow("办公环境", key: "workplaceRating", value: binding(\.workplaceRating), low: "条件较差", high: "舒适便利")
                    ratingRow("福利保障体验", key: "benefitsRating", value: binding(\.benefitsRating), low: "保障不足", high: "保障完善")
                    ratingRow("职业成长空间", key: "growthRating", value: binding(\.growthRating), low: "几乎没有", high: "成长明显")
                    ratingRow("工作自主性", key: "autonomyRating", value: binding(\.autonomyRating), low: "严格管控", high: "自主安排")
                    ratingRow("技能可迁移性", key: "skillTransferability", value: binding(\.skillTransferability), low: "技能封闭", high: "行业通用")
                }
            }

            SettingsCard(title: "六维评分雷达图", subtitle: "", icon: "chart.xyaxis.line") {
                RadarChartView(values: result.dimensions.map(\.score), labels: result.dimensions.map(\.title)).frame(height: 280)
                VStack(spacing: 10) {
                    ForEach(result.dimensions) { dimension in
                        scoreLine(dimension.title, score: dimension.score, weight: "权重 \(Int(dimension.weight * 100))%")
                    }
                }
            }

            SettingsCard(title: "经济价值拆解", subtitle: "", icon: "yensign.circle") {
                VStack(spacing: 9) {
                    reportRow("年度税后 / 当前口径薪酬", NumericFormatting.currency(SalaryCalculator.snapshot(settings: model.settings).annualSalary, fractionDigits: 0))
                    reportRow("班车、餐补及住房补贴折算", NumericFormatting.currency(result.annualBenefitSavings, fractionDigits: 0))
                    reportRow("年度住房支出", "−" + NumericFormatting.currency(result.annualHousingCost, fractionDigits: 0))
                    Divider()
                    reportRow("年度净经济价值", NumericFormatting.currency(result.annualNetEconomicValue, fractionDigits: 0), emphasis: true)
                    reportRow("年度投入时间", "\(NumericFormatting.number(result.annualCommittedHours, fractionDigits: 1)) 小时")
                    reportRow("有效折算时薪", NumericFormatting.currency(result.effectiveHourlyValue, fractionDigits: 2), emphasis: true)
                }
            }

            SettingsCard(title: "改进建议", subtitle: "", icon: "lightbulb") {
                VStack(alignment: .leading, spacing: 9) {
                    ForEach(Array(result.suggestions.enumerated()), id: \.offset) { index, suggestion in
                        HStack(alignment: .top, spacing: 8) {
                            Text("\(index + 1).").font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
                            Text(suggestion).font(.system(size: 11)).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
            HStack {
                Button { showingExporter = true } label: { Label("导出完整报告（HTML）", systemImage: "square.and.arrow.down") }
                    .buttonStyle(.borderedProminent)
                Spacer()
            }
            HStack(alignment: .top, spacing: 5) {
                Image(systemName: "info.circle")
                Text("模型采用透明启发式规则；所有可编辑资料均参与六维评分，背景因素使用较小权重，避免单一选项主导结果。城市层级系数为粗略分类，不是官方生活成本指数。填写参考年薪可改善薪酬比较；未填写时按折算时薪分档。")
                    .fixedSize(horizontal: false, vertical: true)
            }
            .font(.system(size: 10)).foregroundStyle(.secondary)
            Text("评分会随有效输入自动重算。数字输入在输入到合法范围内时即时更新；年龄、学历、院校、学习形式、工作年限、岗位级别、行业、工作城市名称及公司类型属于背景资料，不直接改变综合分。")
                .font(.system(size: 10)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        .fileExporter(isPresented: $showingExporter, document: WorkAssessmentReportDocument(html: reportHTML), contentType: .html,
                      defaultFilename: "当前工作评估报告-\(Date.now.formatted(.iso8601.year().month().day()))") { result in
            if case .failure(let error) = result { exportMessage = "导出失败：\(error.localizedDescription)" }
            if case .success = result { exportMessage = "报告已导出。可用浏览器打开，并通过打印功能另存为 PDF。" }
        }
        .alert("工作评分报告", isPresented: Binding(get: { exportMessage != nil }, set: { if !$0 { exportMessage = nil } })) {
            Button("确定", role: .cancel) { exportMessage = nil }
        } message: { Text(exportMessage ?? "") }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var reportHTML: String {
        let rows = result.dimensions.map { "<tr><td>\(escapeHTML($0.title))</td><td>\(Int($0.weight * 100))%</td><td>\(String(format: "%.1f", $0.score))</td></tr>" }.joined()
        let labels = result.dimensions.map { "\"\(escapeHTML($0.title))\"" }.joined(separator: ",")
        let values = result.dimensions.map { String(format: "%.1f", $0.score) }.joined(separator: ",")
        let radarVertices = result.dimensions.enumerated().map { index, dimension -> String in
            let angle = -Double.pi / 2 + 2 * Double.pi * Double(index) / Double(result.dimensions.count)
            let radius = 125.0 * min(1, max(0, dimension.score / 100))
            return String(format: "%.1f,%.1f", 180 + cos(angle) * radius, 155 + sin(angle) * radius)
        }.joined(separator: " ")
        let radarLabels = result.dimensions.enumerated().map { index, dimension -> String in
            let angle = -Double.pi / 2 + 2 * Double.pi * Double(index) / Double(result.dimensions.count)
            let x = 180 + cos(angle) * 148
            let y = 155 + sin(angle) * 148 + 4
            let anchor = cos(angle) > 0.25 ? "start" : (cos(angle) < -0.25 ? "end" : "middle")
            return String(format: "<text x=\"%.1f\" y=\"%.1f\" text-anchor=\"%@\" font-size=\"10\" fill=\"#626b78\">%@</text>", x, y, anchor, escapeHTML(dimension.title))
        }.joined()
        let suggestions = result.suggestions.map { "<li>\(escapeHTML($0))</li>" }.joined()
        return """
        <!doctype html><html lang="zh-CN"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>当前工作评估报告</title>
        <style>body{font-family:-apple-system,BlinkMacSystemFont,"PingFang SC",sans-serif;color:#20242c;max-width:920px;margin:36px auto;padding:0 24px;line-height:1.65}h1{margin-bottom:4px}.muted{color:#687080}.score{font-size:48px;font-weight:750}.grid{display:grid;grid-template-columns:repeat(3,1fr);gap:12px}.tile{background:#f3f5f8;padding:14px;border-radius:10px}table{width:100%;border-collapse:collapse}td,th{text-align:left;padding:9px;border-bottom:1px solid #e3e6eb}.bar{height:9px;background:#e6e9ef;border-radius:9px;overflow:hidden}.bar i{display:block;height:100%;background:#4778c7}svg{max-width:440px;width:100%;display:block;margin:auto}.section{margin-top:30px;page-break-inside:avoid}@media print{body{margin:12mm auto}.section{page-break-inside:avoid}}</style></head><body>
        <h1>当前工作综合评估报告</h1><div class="muted">生成时间：\(Date.now.formatted(date: .long, time: .shortened)) · 模型版本：V2</div>
        <div class="score">\(String(format: "%.1f", result.total)) / 100</div><strong>\(result.grade)</strong><p>\(escapeHTML(result.summary))</p>
        <div class="grid"><div class="tile">有效折算时薪<br><b>\(escapeHTML(NumericFormatting.currency(result.effectiveHourlyValue, fractionDigits: 2)))</b></div><div class="tile">预计年工作日<br><b>\(Int(result.annualWorkdays)) 天</b></div><div class="tile">资料完整度<br><b>\(Int(result.dataCompleteness))%</b></div></div>
        <div class="section"><h2>个人与岗位背景</h2><p>年龄：\(profile.age) 岁；学历：\(profile.education.rawValue)；院校：\(profile.schoolTier.rawValue)；学习形式：\(profile.educationForm.rawValue)；工作年限：\(profile.totalExperienceYears) 年；本公司年限：\(profile.currentTenureYears) 年；岗位级别：\(profile.roleLevel.rawValue)</p><p>行业：\(escapeHTML(profile.industry.isEmpty ? "未填写" : profile.industry))；工作城市：\(escapeHTML(profile.workCity.isEmpty ? "未填写" : profile.workCity))（\(profile.cityTier.rawValue)）；\(profile.isHometown ? "家乡就业" : "异地就业")；参考年薪：\(Int(profile.referenceAnnualSalary)) 元</p></div>
        <div class="section"><h2>工作制度与时间</h2><p>每周计划工作日：\(model.settings.workdays.count) 天；每日计划工作：\(String(format: "%.1f", result.dailyWorkHours)) 小时；每日往返通勤：\(Int(profile.commuteMinutesPerDay)) 分钟；每周居家办公：\(profile.workFromHomeDaysPerWeek) 天；带薪年假：\(profile.annualLeaveDays) 天；带薪病假：\(profile.paidSickLeaveDays) 天；每周加班：\(profile.weeklyOvertimeHours) 小时；每周待命：\(profile.weeklyStandbyHours) 小时。</p></div>
        <div class="section"><h2>六维评分</h2><svg viewBox="0 0 360 310" role="img" aria-label="六维评分雷达图"><polygon points="180,30 288,92 288,218 180,280 72,218 72,92" fill="none" stroke="#d7dce4"/><polygon points="180,61 261,108 261,202 180,249 99,202 99,108" fill="none" stroke="#e3e7ed"/><polygon points="180,92 234,123 234,187 180,218 126,187 126,123" fill="none" stroke="#e3e7ed"/><polygon points="180,123 207,139 207,171 180,186 153,171 153,139" fill="none" stroke="#e3e7ed"/><polygon points="\(radarVertices)" fill="#4778c733" stroke="#4778c7" stroke-width="2"/>\(radarLabels)</svg><table><thead><tr><th>维度</th><th>权重</th><th>得分</th></tr></thead><tbody>\(rows)</tbody></table><h3>评分雷达数据</h3><p class="muted">\(labels) · \(values)</p></div>
        <div class="section"><h2>经济价值拆解</h2><p>年度净经济价值：\(escapeHTML(NumericFormatting.currency(result.annualNetEconomicValue, fractionDigits: 0)))；年度福利节省：\(escapeHTML(NumericFormatting.currency(result.annualBenefitSavings, fractionDigits: 0)))；年度住房支出：\(escapeHTML(NumericFormatting.currency(result.annualHousingCost, fractionDigits: 0)))；年度投入时间：\(Int(result.annualCommittedHours)) 小时。</p><p>月住房成本：\(Int(profile.monthlyHousingCost)) 元；月住房补贴：\(Int(profile.monthlyHousingSubsidy)) 元；每周加班：\(profile.weeklyOvertimeHours) 小时；每周待命：\(profile.weeklyStandbyHours) 小时。</p></div>
        <div class="section"><h2>公司保障与福利</h2><p>公司类型：\(profile.companyType.rawValue)；合同：\(profile.contractType.rawValue)；班车：\(profile.shuttleProvided ? "有" : "无")（每月节省交通费 \(Int(profile.shuttleMonthlySavings)) 元，额外耗时 \(Int(profile.shuttleExtraCommuteMinutes)) 分钟/天）；食堂：\(profile.cafeteriaProvided ? "有" : "无")（每工作日节省餐费 \(Int(profile.mealSavingsPerWorkday)) 元）；社保合规评价：\(profile.socialInsuranceCompliant)/5；工资发放评价：\(profile.wagePaymentReliability)/5；岗位稳定性：\(profile.stabilityRating)/5；管理：\(profile.managerRating)/5；团队：\(profile.teamRating)/5；办公环境：\(profile.workplaceRating)/5；成长：\(profile.growthRating)/5；自主性：\(profile.autonomyRating)/5；技能可迁移性：\(profile.skillTransferability)/5。</p></div>
        <div class="section"><h2>改进建议</h2><ol>\(suggestions)</ol></div>
        <div class="section muted"><h2>模型说明</h2><p>六维权重：薪酬回报 25%、工作生活 20%、职业发展 15%、福利环境 15%、稳定保障 15%、地域适配 10%。参考项目的原始实现采用 PPP 日薪、学历系数、经验倍数和环境乘数等启发式公式；本版本保留其关注因素，但改为六维加权评分，并不追求逐项复刻原始系数。年龄、学历、院校层次和学习形式仅用于报告背景，不直接决定分数；工作年限和岗位级别也不直接加分。班车节省金额、额外通勤时间分别计入经济价值与时间成本；食堂仅按用户填写的每工作日节省金额折算，避免重复计入福利评价。城市层级系数为粗略启发式，不是官方指数；该分数不构成辞职或接受 Offer 的自动决策依据。</p></div>
        </body></html>
        """
    }

    private func escapeHTML(_ value: String) -> String {
        value.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\"", with: "&quot;")
    }

    private var scoreColor: Color {
        switch result.total { case 85...: return .green; case 70..<85: return .teal; case 55..<70: return .orange; default: return .red }
    }

    private func binding<Value>(_ keyPath: WritableKeyPath<WorkAssessmentProfile, Value>) -> Binding<Value> {
        let key = String(describing: keyPath).split(separator: ".").last.map(String.init) ?? ""
        return Binding(get: { model.workAssessment[keyPath: keyPath] }, set: {
            model.workAssessment[keyPath: keyPath] = $0
            if !key.isEmpty { model.workAssessment.confirmedFields.insert(key) }
        })
    }
    private func intBinding(_ keyPath: WritableKeyPath<WorkAssessmentProfile, Int>) -> Binding<Double> {
        let key = String(describing: keyPath).split(separator: ".").last.map(String.init) ?? ""
        return Binding(get: { Double(model.workAssessment[keyPath: keyPath]) }, set: {
            model.workAssessment[keyPath: keyPath] = Int($0.rounded())
            if !key.isEmpty { model.workAssessment.confirmedFields.insert(key) }
        })
    }
    private func metric(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.system(size: 10)).foregroundStyle(.secondary)
            Text(value).font(.system(size: 12, weight: .semibold, design: .rounded)).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10).background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 10))
    }
    private func assessmentToggleRow(_ title: String, key: String, subtitle: String, isOn: Binding<Bool>) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: 11, weight: .medium))
                Text(subtitle).font(.system(size: 9)).foregroundStyle(.secondary)
            }
            Spacer(minLength: 6)
            Toggle(title, isOn: isOn).labelsHidden().toggleStyle(.switch).controlSize(.small)
        }
        .contentShape(Rectangle())
        .simultaneousGesture(TapGesture().onEnded { model.workAssessment.confirmedFields.insert(key) })
    }
    private func readonlyRow(_ title: String, _ value: String) -> some View {
        HStack { Text(title).font(.system(size: 12)); Spacer(); Text(value).font(.system(size: 12, weight: .medium, design: .rounded)) }
    }
    private func readonlyField(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.system(size: 10, weight: .medium)).foregroundStyle(.secondary)
            Text(value).font(.system(size: 12, weight: .semibold, design: .rounded)).frame(maxWidth: .infinity, minHeight: 24, alignment: .leading)
        }
        .padding(10).background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 10))
    }
    private func reportRow(_ title: String, _ value: String, emphasis: Bool = false) -> some View {
        HStack { Text(title).font(.system(size: 12, weight: emphasis ? .semibold : .regular)); Spacer(); Text(value).font(.system(size: 12, weight: emphasis ? .bold : .medium, design: .rounded)) }
    }
    private func numericRow(_ title: String, value: Binding<Double>, suffix: String, range: ClosedRange<Double>, onCommit: (() -> Void)? = nil) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.system(size: 10, weight: .medium)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 5) {
                AssessmentNumberField(value: value, suffix: suffix, range: range, onCommit: onCommit).frame(maxWidth: .infinity)
                Text(suffix).font(.system(size: 10)).foregroundStyle(.secondary)
            }
        }
        .padding(10).background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 10))
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    private func enumPicker<T: RawRepresentable & CaseIterable & Identifiable & Hashable>(_ title: String, key: String, value: Binding<T>, options: [T]) -> some View where T.RawValue == String {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).font(.system(size: 10, weight: .medium)).foregroundStyle(.secondary)
            Picker(title, selection: value) { ForEach(options) { option in Text(option.rawValue).tag(option) } }
                .labelsHidden().frame(maxWidth: .infinity, alignment: .leading)
                .simultaneousGesture(TapGesture().onEnded { model.workAssessment.confirmedFields.insert(key) })
        }
        .padding(10).background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 10))
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    private func textRow(_ title: String, value: Binding<String>, placeholder: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.system(size: 10, weight: .medium)).foregroundStyle(.secondary)
            TextField(placeholder, text: value).textFieldStyle(.roundedBorder).frame(maxWidth: .infinity)
        }
        .padding(10).background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 10))
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    private func ratingRow(_ title: String, key: String, value: Binding<Int>, low: String, high: String) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(title).font(.system(size: 10, weight: .medium)).lineLimit(2)
                Spacer(minLength: 3)
                Text("\(value.wrappedValue)/5").font(.system(size: 11, weight: .semibold, design: .rounded).monospacedDigit()).foregroundStyle(Color.accentColor)
            }
            Slider(value: Binding(get: { Double(value.wrappedValue) }, set: { value.wrappedValue = min(5, max(1, Int($0.rounded()))) }), in: 1...5, step: 1)
            HStack { Text(low); Spacer(); Text(high) }.font(.system(size: 9)).foregroundStyle(.secondary)
        }
        .padding(10).background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 10))
        .contentShape(Rectangle())
        .simultaneousGesture(TapGesture().onEnded { model.workAssessment.confirmedFields.insert(key) })
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    private func scoreLine(_ title: String, score: Double, weight: String) -> some View {
        VStack(spacing: 5) {
            HStack { Text(title).font(.system(size: 12, weight: .medium)); Spacer(); Text(weight).font(.system(size: 10)).foregroundStyle(.secondary); Text(NumericFormatting.number(score, fractionDigits: 1)).font(.system(size: 12, weight: .semibold, design: .rounded).monospacedDigit()).frame(width: 46, alignment: .trailing) }
            ProgressView(value: score, total: 100).tint(score >= 70 ? .green : score >= 55 ? .orange : .red)
        }
    }
}

/// 数字输入在编辑期间只维护草稿；失焦或提交时才统一解析并校验边界。
private struct AssessmentNumberField: View {
    @Binding var value: Double
    let suffix: String
    let range: ClosedRange<Double>
    var onCommit: (() -> Void)? = nil
    @State private var draft = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        TextField(suffix, text: $draft)
            .textFieldStyle(.roundedBorder)
            .multilineTextAlignment(.trailing)
            .focused($isFocused)
            .onAppear { draft = Self.format(value) }
            .onChange(of: isFocused) { focused in
                if !focused { commit() }
            }
            .onChange(of: value) { newValue in
                if !isFocused { draft = Self.format(newValue) }
            }
            .onChange(of: draft) { text in
                guard isFocused, let parsed = Self.parse(text), parsed.isFinite, range.contains(parsed) else { return }
                value = parsed
                onCommit?()
            }
            .onSubmit { commit(); isFocused = false }
    }

    private func commit() {
        let trimmed = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        let parsed = Self.parse(trimmed)
        let candidate = parsed.flatMap { $0.isFinite ? $0 : nil } ?? range.lowerBound
        let clamped = min(range.upperBound, max(range.lowerBound, candidate))
        value = clamped
        draft = Self.format(clamped)
        onCommit?()
    }

    private static func parse(_ text: String) -> Double? {
        guard !text.isEmpty else { return nil }
        let formatter = NumberFormatter()
        formatter.locale = .current
        formatter.numberStyle = .decimal
        return formatter.number(from: text)?.doubleValue ?? Double(text)
    }

    private static func format(_ value: Double) -> String {
        value.rounded() == value ? String(Int(value)) : String(value)
    }
}

private struct AssessmentIntegerField: View {
    @Binding var value: Int
    let range: ClosedRange<Int>
    @State private var draft = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        TextField("1–5", text: $draft)
            .textFieldStyle(.roundedBorder)
            .multilineTextAlignment(.center)
            .focused($isFocused)
            .onAppear { draft = String(value) }
            .onChange(of: isFocused) { focused in
                if !focused { commit() }
            }
            .onChange(of: value) { newValue in
                if !isFocused { draft = String(newValue) }
            }
            .onSubmit { commit(); isFocused = false }
    }

    private func commit() {
        let parsed = Int(draft.trimmingCharacters(in: .whitespacesAndNewlines)) ?? range.lowerBound
        let clamped = min(range.upperBound, max(range.lowerBound, parsed))
        value = clamped
        draft = String(clamped)
    }
}

private struct RadarChartView: View {
    let values: [Double]
    let labels: [String]
    var body: some View {
        GeometryReader { proxy in
            let size = min(proxy.size.width, proxy.size.height - 26)
            let center = CGPoint(x: proxy.size.width / 2, y: proxy.size.height / 2)
            let radius = max(30, size * 0.34)
            ZStack {
                ForEach(1...4, id: \.self) { ring in
                    polygon(center: center, radius: radius * Double(ring) / 4, count: max(3, values.count))
                        .stroke(Color.secondary.opacity(0.20), lineWidth: 1)
                }
                ForEach(0..<values.count, id: \.self) { index in
                    Path { path in
                        let point = vertex(center: center, radius: radius, index: index, count: values.count)
                        path.move(to: center); path.addLine(to: point)
                    }.stroke(Color.secondary.opacity(0.25), lineWidth: 1)
                }
                dataPolygon(center: center, radius: radius).fill(Color.accentColor.opacity(0.20))
                dataPolygon(center: center, radius: radius).stroke(Color.accentColor, lineWidth: 2)
                ForEach(0..<values.count, id: \.self) { index in
                    let point = vertex(center: center, radius: radius * min(1, max(0, values[index] / 100)), index: index, count: values.count)
                    Circle().fill(Color.accentColor).frame(width: 6, height: 6).position(point)
                    let labelPoint = vertex(center: center, radius: radius + 23, index: index, count: values.count)
                    Text(labels[index]).font(.system(size: 10, weight: .medium)).foregroundStyle(.secondary).position(labelPoint)
                }
            }
        }
    }
    private func vertex(center: CGPoint, radius: Double, index: Int, count: Int) -> CGPoint {
        let angle = -Double.pi / 2 + 2 * Double.pi * Double(index) / Double(max(1, count))
        return CGPoint(x: center.x + cos(angle) * radius, y: center.y + sin(angle) * radius)
    }
    private func polygon(center: CGPoint, radius: Double, count: Int) -> Path {
        Path { path in
            for index in 0..<count {
                let point = vertex(center: center, radius: radius, index: index, count: count)
                if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
            }
            path.closeSubpath()
        }
    }
    private func dataPolygon(center: CGPoint, radius: Double) -> Path {
        Path { path in
            for index in values.indices {
                let point = vertex(center: center, radius: radius * min(1, max(0, values[index] / 100)), index: index, count: values.count)
                if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
            }
            path.closeSubpath()
        }
    }
}
