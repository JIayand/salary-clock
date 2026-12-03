import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @EnvironmentObject private var model: SalaryClockModel
    @State private var selectedCategory = "薪资与家庭"
    @State private var selectedTaxProfile = "self"
    @State private var manualSearch = ""
    @State private var expandedManualCategories: Set<String> = ["快速入门"]
    @State private var selectedChangelogVersion: String?
    @State private var expandedChangelogMajors: Set<String> = []
    @State private var isChangelogTextExpanded = false
    @State private var showingConfigExporter = false
    @State private var showingConfigImporter = false
    @State private var pendingImportedSettings: SalarySettings?
    @State private var showingImportConfirmation = false
    @State private var configTransferMessage: String?
    @AppStorage("salary-clock.hasSeenSetupGuide") private var hasSeenSetupGuide = false

    private var profileWorkdays: Binding<Set<Int>> {
        Binding(
            get: {
                model.settings.familyMembers.first(where: { $0.id.uuidString == selectedTaxProfile })?.workdays
                    ?? model.settings.workdays
            },
            set: { value in
                guard let index = model.settings.familyMembers.firstIndex(where: { $0.id.uuidString == selectedTaxProfile }) else {
                    model.settings.workdays = value
                    return
                }
                model.settings.familyMembers[index].workdays = value
            }
        )
    }

    private var schedulePreset: Binding<String> {
        Binding(
            get: {
                if profileWorkdays.wrappedValue == Set([2, 3, 4, 5, 6]) { return "双休" }
                if profileWorkdays.wrappedValue == Set([2, 3, 4, 5, 6, 7]) { return "单休" }
                return "自定义"
            },
            set: { value in
                if value == "双休" { profileWorkdays.wrappedValue = Set([2, 3, 4, 5, 6]) }
                if value == "单休" { profileWorkdays.wrappedValue = Set([2, 3, 4, 5, 6, 7]) }
            }
        )
    }

    private var categories: [(String, String, String)] {
        [("桌面显示", "rectangle.on.rectangle", ""),
         ("薪资与家庭", "yensign.circle", ""),
         ("工作评分", "chart.bar.xaxis.ascending", ""),
         ("摸鱼设置", "timer", ""),
         ("提醒与目标", "bell.badge", ""),
         ("通用设置", "slider.horizontal.3", ""),
         ("操作手册", "book.closed", ""),
         ("关于", "info.circle", "")]
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                sidebar
                Rectangle().fill(Color.primary.opacity(0.07)).frame(width: 1)
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        if selectedCategory == "薪资与家庭" && !hasSeenSetupGuide {
                            setupGuideCard
                        }
                        if selectedCategory == "薪资与家庭" {
                            sectionHeading
                            // Person selection and every per-person work rule stay together
                            // at the top, independently of the salary calculation card.
                            profileSelectorSection
                            scheduleSection
                            profileScheduleSection
                            salarySection
                            familySection
                            taxSection
                        } else {
                            sectionHeading
                            if selectedCategory == "桌面显示" {
                                displaySection
                            } else if selectedCategory == "工作评分" {
                                WorkAssessmentView()
                            } else if selectedCategory == "摸鱼设置" {
                                EffectiveWorkSettingsSection()
                            } else if selectedCategory == "提醒与目标" {
                                wishListSection
                                reminderSection
                            } else if selectedCategory == "操作手册" {
                                manualSection
                            } else if selectedCategory == "关于" {
                                aboutSection
                            } else if selectedCategory == "通用设置" {
                                appearanceSection
                                privacySection
                                configurationTransferSection
                            } else {
                                appearanceSection
                                privacySection
                            }
                        }
                    }
                    .padding(22)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .scrollIndicators(.automatic)
                .background(Color(nsColor: .windowBackgroundColor))
                .transaction { transaction in
                    transaction.animation = nil
                }
            }
        }
        .frame(minWidth: 720, minHeight: 620)
        .background(Color(nsColor: .windowBackgroundColor))
        .preferredColorScheme(nil)
        .environment(\.locale, model.settings.language.locale)
        .fileExporter(
            isPresented: $showingConfigExporter,
            document: SalarySettingsDocument(settings: model.settings),
            contentType: .json,
            defaultFilename: "薪资时钟配置-\(Date.now.formatted(.iso8601.year().month().day()))"
        ) { result in
            if case .failure(let error) = result { configTransferMessage = "导出失败：\(error.localizedDescription)" }
            if case .success = result { configTransferMessage = "配置已导出。" }
        }
        .fileImporter(isPresented: $showingConfigImporter, allowedContentTypes: [.json], allowsMultipleSelection: false) { result in
            do {
                let urls = try result.get()
                guard let url = urls.first else { return }
                let accessed = url.startAccessingSecurityScopedResource()
                defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                let data = try Data(contentsOf: url)
                let imported = try JSONDecoder().decode(SalarySettings.self, from: data)
                pendingImportedSettings = imported
                showingImportConfirmation = true
            } catch {
                configTransferMessage = "导入失败：文件无效或格式不受支持。\(error.localizedDescription)"
            }
        }
        .alert("导入配置", isPresented: $showingImportConfirmation) {
            Button("取消", role: .cancel) { pendingImportedSettings = nil }
            Button("覆盖当前配置", role: .destructive) {
                if let imported = pendingImportedSettings {
                    model.settings = imported
                    configTransferMessage = "配置已导入并生效。"
                }
                pendingImportedSettings = nil
            }
        } message: {
            Text("导入将覆盖当前薪资、工作时间、家庭成员、显示偏好、提醒和愿望清单配置。此操作不会导入历史加班记录、休息记录或系统通知权限。建议先导出备份。")
        }
        .alert("配置导入与导出", isPresented: Binding(
            get: { configTransferMessage != nil },
            set: { if !$0 { configTransferMessage = nil } }
        )) {
            Button("确定", role: .cancel) { configTransferMessage = nil }
        } message: {
            Text(configTransferMessage ?? "")
        }
    }

    private var setupGuideCard: some View {
        SettingsCard(title: "首次使用引导", subtitle: "", icon: "list.clipboard") {
            VStack(alignment: .leading, spacing: 8) {
                Label("必填：月薪（本人及需要统计的家庭成员分别填写）", systemImage: "asterisk.circle.fill")
                Label("必填：每周至少选择一个工作日", systemImage: "asterisk.circle.fill")
                Label("必填：上班时间和下班时间", systemImage: "asterisk.circle.fill")
                HStack(spacing: 5) {
                    Text("其他项目可按需设置")
                    HelpPopover(title: "首次使用说明", message: "月薪、工作日和上下班时间是基础配置。午休、年终奖、税后工资和提醒均可按实际情况选择；所有设置自动保存。")
                }
                HStack {
                    Button("查看操作手册") { selectedCategory = "操作手册" }
                        .buttonStyle(.bordered).controlSize(.small)
                    Spacer()
                    Button("知道了") { hasSeenSetupGuide = true }
                        .buttonStyle(.borderedProminent).controlSize(.small)
                }
            }
            .font(.system(size: 11))
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 5) {
            ForEach(categories, id: \.0) { item in
                let selected = selectedCategory == item.0
                Button { selectedCategory = item.0 } label: {
                    HStack(spacing: 10) {
                        Image(systemName: item.1)
                            .font(.system(size: 14, weight: .medium))
                            .frame(width: 20)
                            .foregroundStyle(selected ? Color.accentColor : Color.secondary)
                        Text(LocalizedStringKey(item.0))
                            .font(.system(size: 13, weight: selected ? .semibold : .medium))
                            .foregroundStyle(selected ? Color.primary : Color.primary.opacity(0.82))
                        Spacer(minLength: 0)
                        if selected { RoundedRectangle(cornerRadius: 2).fill(Color.accentColor).frame(width: 3, height: 24) }
                    }
                    .padding(.horizontal, 10).padding(.vertical, 10)
                    .background(selected ? Color.accentColor.opacity(0.10) : Color.clear,
                                in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .animation(.easeInOut(duration: 0.16), value: selected)
                    .contentShape(RoundedRectangle(cornerRadius: 9))
                }
                .buttonStyle(.plain)
                .focusable(false)
            }
            Spacer()
            VStack(alignment: .leading, spacing: 7) {
                Label("自动保存", systemImage: "checkmark.circle.fill")
                    .font(.system(size: 11, weight: .medium)).foregroundStyle(.green)
                Divider()
                Button {
                    selectedCategory = "关于"
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "info.circle")
                            .font(.system(size: 10))
                        Text("版本信息")
                            .font(.system(size: 9))
                        Spacer(minLength: 4)
                        Text("v\(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—")")
                            .font(.system(size: 9, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("查看应用版本与构建信息")
            }
            .padding(11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 9))
            .padding(10)
        }
        .frame(width: 190)
        .frame(maxHeight: .infinity)
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.72))
    }

    private var sectionHeading: some View {
        Text(LocalizedStringKey(selectedCategory))
            .font(.system(size: 21, weight: .bold))
        .padding(.bottom, 2)
    }


    private var profileSelectorSection: some View {
        SettingsCard(title: "当前人员", subtitle: "", icon: "person.crop.circle") {
            HStack(spacing: 5) {
                Text("切换配置人员")
                HelpPopover(title: "人员配置", message: "选择本人或家庭成员后，薪资、每周工作日、上下班时间、午休和税后工资均切换为该人员的独立配置。法定节假日历由所有人员共用。")
            }
            ScrollView(.horizontal) {
                HStack(spacing: 7) {
                    taxProfileTab(title: "本人", id: "self")
                    ForEach(model.settings.familyMembers) { member in
                        taxProfileTab(title: member.name.isEmpty ? "未命名成员" : member.name, id: member.id.uuidString)
                    }
                }
                .padding(.vertical, 2)
            }
            .scrollIndicators(.hidden)
        }
    }

    private var salarySection: some View {
        SettingsCard(title: "薪资计算", subtitle: "", icon: "yensign.circle") {
            HStack(spacing: 5) {
                HStack(spacing: 3) {
                    Text("月薪（元）")
                    Text("*").foregroundStyle(.red).fontWeight(.bold)
                }
                HelpPopover(title: "薪资计算口径", message: "日薪按月薪除以当月计薪工作日计算；时薪按日薪除以每日有效工时计算。今日收入按当日工作进度估算。本周和本月累计包含已完成工作日及今天的实时进度。午休仅在开启后扣除。")
                Spacer()
                TextField("请输入月薪", value: profileDoubleBinding(\.monthlySalary, member: \.monthlySalary), format: .number.grouping(.automatic).precision(.fractionLength(0...2)))
                    .multilineTextAlignment(.trailing)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 142)
            }
            HStack {
                HStack(spacing: 5) {
                    Text("年终奖（元/年）")
                    HelpPopover(title: "年终奖计算", message: "填写全年预计或实际年终奖金额。年终奖计入年薪展示，不参与今日收入、日薪和时薪计算；当前税后模式暂不单独估算年终奖个税。")
                }
                Spacer()
                TextField("未发放可填 0", value: profileDoubleBinding(\.yearEndBonus, member: \.yearEndBonus), format: .number.grouping(.automatic).precision(.fractionLength(0...2)))
                    .multilineTextAlignment(.trailing)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 142)
            }
        }
    }

    private var profileScheduleSection: some View {
        SettingsCard(title: "工作时间", subtitle: "", icon: "clock") {
            VStack(alignment: .leading, spacing: 10) {
                Label("工作时段", systemImage: "sun.max")
                    .font(.system(size: 10, weight: .semibold)).foregroundStyle(.secondary)
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], alignment: .leading, spacing: 10) {
                    timeField("上班时间 *", hour: profileIntBinding(\.startHour, member: \.startHour), minute: profileIntBinding(\.startMinute, member: \.startMinute))
                    timeField("下班时间 *", hour: profileIntBinding(\.endHour, member: \.endHour), minute: profileIntBinding(\.endMinute, member: \.endMinute))
                }
                Divider().overlay(Color.primary.opacity(0.04))
                ToggleRow(title: "启用午休", subtitle: "午休时间会从每日计薪工时中扣除", isOn: profileBoolBinding(\.lunchBreakEnabled, member: \.lunchBreakEnabled)) {
                    HelpPopover(title: "午休设置", message: "只有实际存在固定午休时段时才开启。关闭后不扣除午休时间，也不会显示午休开始和结束设置。")
                }
                if profileBoolBinding(\.lunchBreakEnabled, member: \.lunchBreakEnabled).wrappedValue {
                    Label("午休时段", systemImage: "cup.and.saucer")
                        .font(.system(size: 10, weight: .semibold)).foregroundStyle(.secondary)
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], alignment: .leading, spacing: 10) {
                        timeField("午休开始", hour: profileIntBinding(\.lunchStartHour, member: \.lunchStartHour), minute: profileIntBinding(\.lunchStartMinute, member: \.lunchStartMinute))
                        timeField("午休结束", hour: profileIntBinding(\.lunchEndHour, member: \.lunchEndHour), minute: profileIntBinding(\.lunchEndMinute, member: \.lunchEndMinute))
                    }
                }
            }
            .padding(12)
            .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
        }
    }

    private var selectedProfileName: String {
        guard let member = selectedTaxMember else { return "本人" }
        return member.name.isEmpty ? "未命名成员" : member.name
    }

    private var familySection: some View {
        SettingsCard(title: "家庭成员", subtitle: "", icon: "person.2.fill") {
            if model.settings.familyMembers.isEmpty {
                VStack(spacing: 9) {
                    Image(systemName: "person.3.sequence.fill").font(.system(size: 26)).foregroundStyle(.secondary.opacity(0.7))
                    Text("还没有家庭成员").font(.system(size: 12, weight: .semibold))
                    Button { addFamilyMember() } label: { Label("添加第一位成员", systemImage: "plus") }
                        .buttonStyle(.borderedProminent).controlSize(.small)
                }
                .frame(maxWidth: .infinity).padding(.vertical, 16)
            } else {
                VStack(spacing: 9) {
                    ForEach($model.settings.familyMembers) { $member in
                        HStack(spacing: 11) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 10).fill(Color.accentColor.opacity(0.11))
                                Text(String(member.name.prefix(1)).isEmpty ? AppLocalization.string("家", language: model.settings.language) : String(member.name.prefix(1)))
                                    .font(.system(size: 15, weight: .semibold)).foregroundStyle(Color.accentColor)
                            }
                            .frame(width: 38, height: 38)
                            VStack(alignment: .leading, spacing: 5) {
                                TextField("成员名称", text: $member.name)
                                    .font(.system(size: 12, weight: .semibold))
                                    .textFieldStyle(.plain)
                            }
                            Spacer(minLength: 4)
                            Button(role: .destructive) {
                                model.settings.familyMembers.removeAll { $0.id == member.id }
                                if selectedTaxProfile == member.id.uuidString { selectedTaxProfile = "self" }
                            } label: {
                                Image(systemName: "trash")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(.secondary)
                                    .frame(width: 28, height: 28)
                                    .background(Color.primary.opacity(0.045), in: Circle())
                            }
                            .buttonStyle(.plain).help("删除成员")
                        }
                        .padding(11)
                        .background(Color(nsColor: .controlBackgroundColor).opacity(0.78), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.primary.opacity(0.045), lineWidth: 1))
                    }
                }
                Button { addFamilyMember() } label: {
                    Label("添加家庭成员", systemImage: "plus.circle.fill")
                        .font(.system(size: 11, weight: .medium))
                }
                .buttonStyle(.bordered).controlSize(.regular)
            }
            HStack(spacing: 5) {
                Text("成员配置说明")
                HelpPopover(title: "家庭成员", message: "每位成员可独立设置薪资、年终奖、每周工作日、上下班时间、午休和税后参数。中国法定节假日及调休日历由全员共用；隐私模式会同时隐藏所有人员的收入金额。")
            }
        }
    }

    private func addFamilyMember() {
        let index = model.settings.familyMembers.count + 1
        var member = FamilySalaryMember(name: AppLocalization.string("家庭成员", language: model.settings.language) + " \(index)", monthlySalary: 10000)
        member.workdays = model.settings.workdays
        member.startHour = model.settings.startHour
        member.startMinute = model.settings.startMinute
        member.endHour = model.settings.endHour
        member.endMinute = model.settings.endMinute
        member.lunchStartHour = model.settings.lunchStartHour
        member.lunchStartMinute = model.settings.lunchStartMinute
        member.lunchEndHour = model.settings.lunchEndHour
        member.lunchEndMinute = model.settings.lunchEndMinute
        member.lunchBreakEnabled = model.settings.lunchBreakEnabled
        model.settings.familyMembers.append(member)
        selectedTaxProfile = member.id.uuidString
    }

    private var taxSection: some View {
        SettingsCard(title: "税后工资", subtitle: "", icon: "receipt") {
            if selectedTaxProfile != "self", let member = selectedTaxMember {
                HStack(spacing: 8) {
                    Image(systemName: "person.crop.circle.fill").foregroundStyle(.tint)
                    Text("正在编辑：\(member.name.isEmpty ? "未命名成员" : member.name)")
                        .font(.system(size: 11, weight: .medium))
                    Spacer()
                }
            }

            HStack {
                Text("使用税后工资计算收入")
                HelpPopover(title: "税后工资估算", message: "开启后，按当前人员的社保、公积金个人缴费、专项附加扣除和预估个税计算收入。请按工资单分别填写社保与公积金缴费基数和个人比例。个税按全年 12 个月工资相同估算，实际金额会受累计预扣、其他收入及扣除影响。")
                Spacer()
                Toggle("使用税后工资计算收入", isOn: taxBoolBinding(\.useAfterTaxSalary, member: \.useAfterTaxSalary))
                    .labelsHidden().toggleStyle(.switch)
            }

            if taxBoolBinding(\.useAfterTaxSalary, member: \.useAfterTaxSalary).wrappedValue {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 10) {
                        taxInputGroup(title: "社保缴费", baseTitle: "社保缴费基数（元/月）", baseHelp: "不是到手工资，也不一定等于本月税前工资。按工资单或随申办中显示的社保缴费基数填写。", base: taxDoubleBinding(\.socialInsuranceBase, member: \.socialInsuranceBase), rateTitle: "个人缴费比例", rate: taxDoubleBinding(\.socialInsuranceRate, member: \.socialInsuranceRate), ratePlaceholder: "10.5")
                        taxInputGroup(title: "住房公积金", baseTitle: "公积金缴费基数（元/月）", baseHelp: "按工资单或公积金账户显示的缴存基数填写。它可能与社保缴费基数不同。", base: taxDoubleBinding(\.housingFundBase, member: \.housingFundBase), rateTitle: "个人缴存比例", rate: taxDoubleBinding(\.housingFundRate, member: \.housingFundRate), ratePlaceholder: "7")
                    }
                    HStack {
                        Text("预计个人社保 + 公积金")
                        Spacer()
                        Text("¥ " + NumericFormatting.number(selectedTaxContributions))
                            .font(.system(size: 12, weight: .medium, design: .rounded).monospacedDigit())
                    }
                    Divider()
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 5) {
                                Text("专项附加扣除（元/月）")
                                HelpPopover(title: "专项附加扣除怎么填？", message: "填写个人所得税专项附加扣除的月度合计，例如子女教育、继续教育、住房贷款利息、住房租金、赡养老人等。没有符合条件的扣除项目就填 0。")
                            }
                        }
                        Spacer()
                        TextField("0", value: taxDoubleBinding(\.monthlySpecialDeductions, member: \.monthlySpecialDeductions), format: .number.grouping(.automatic).precision(.fractionLength(0...2)))
                            .multilineTextAlignment(.trailing).textFieldStyle(.roundedBorder).frame(width: 112)
                    }
                    Divider()
                    HStack {
                        Text("预计税后月薪")
                        Spacer()
                        Text("¥ " + NumericFormatting.number(selectedTaxSnapshot.netMonthlySalary))
                            .font(.system(size: 17, weight: .semibold, design: .rounded).monospacedDigit())
                    }
                    HStack {
                        Text("预计月度个税")
                        Spacer()
                        Text("¥ " + NumericFormatting.number(selectedTaxSnapshot.tax))
                            .font(.system(size: 12, weight: .medium, design: .rounded).monospacedDigit())
                    }
                }
                .padding(12)
                .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .animation(.easeInOut(duration: 0.18), value: taxBoolBinding(\.useAfterTaxSalary, member: \.useAfterTaxSalary).wrappedValue)
    }

    private func taxInputGroup(
        title: String,
        baseTitle: String,
        baseHelp: String,
        base: Binding<Double>,
        rateTitle: String,
        rate: Binding<Double>,
        ratePlaceholder: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title).font(.system(size: 12, weight: .semibold))
            HStack(spacing: 4) {
                Text(baseTitle).font(.system(size: 11, weight: .medium))
                HelpPopover(title: baseTitle, message: baseHelp)
            }
            TextField(baseTitle, value: base, format: .number.grouping(.automatic).precision(.fractionLength(0...2)))
                .textFieldStyle(.roundedBorder)
            Text(rateTitle).font(.system(size: 11, weight: .medium))
            HStack(spacing: 4) {
                TextField(ratePlaceholder, value: rate, format: .number.grouping(.automatic).precision(.fractionLength(0...2)))
                    .textFieldStyle(.roundedBorder)
                Text("%").foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.85), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
    }

    private func taxProfileTab(title: String, id: String) -> some View {
        let selected = selectedTaxProfile == id
        return Button {
            selectedTaxProfile = id
        } label: {
            HStack(spacing: 5) {
                Image(systemName: id == "self" ? "person.crop.circle" : "person")
                    .font(.system(size: 10, weight: .medium))
                Text(title).font(.system(size: 11, weight: selected ? .semibold : .medium))
            }
            .foregroundStyle(selected ? Color.accentColor : Color.secondary)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(selected ? Color.accentColor.opacity(0.12) : Color.primary.opacity(0.045),
                        in: Capsule())
            .overlay(Capsule().stroke(selected ? Color.accentColor.opacity(0.24) : Color.clear, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .focusable(false)
    }

    private var selectedTaxMember: FamilySalaryMember? {
        model.settings.familyMembers.first { $0.id.uuidString == selectedTaxProfile }
    }

    private var selectedTaxSnapshot: SalarySnapshot {
        guard let member = selectedTaxMember else { return model.snapshot }
        return model.snapshot(for: member)
    }

    private var selectedTaxContributions: Double {
        guard let member = selectedTaxMember else {
            return SalaryCalculator.estimatedMonthlyContributions(settings: model.settings)
        }
        var settings = model.settings
        settings.monthlySalary = member.monthlySalary
        settings.socialInsuranceBase = member.socialInsuranceBase
        settings.socialInsuranceRate = member.socialInsuranceRate
        settings.housingFundBase = member.housingFundBase
        settings.housingFundRate = member.housingFundRate
        return SalaryCalculator.estimatedMonthlyContributions(settings: settings)
    }

    private func profileDoubleBinding(
        _ setting: WritableKeyPath<SalarySettings, Double>,
        member memberKeyPath: WritableKeyPath<FamilySalaryMember, Double>
    ) -> Binding<Double> {
        Binding(
            get: {
                guard let index = model.settings.familyMembers.firstIndex(where: { $0.id.uuidString == selectedTaxProfile }) else {
                    return model.settings[keyPath: setting]
                }
                return model.settings.familyMembers[index][keyPath: memberKeyPath]
            },
            set: { value in
                guard let index = model.settings.familyMembers.firstIndex(where: { $0.id.uuidString == selectedTaxProfile }) else {
                    model.settings[keyPath: setting] = value
                    return
                }
                model.settings.familyMembers[index][keyPath: memberKeyPath] = value
            }
        )
    }

    private func profileBoolBinding(
        _ setting: WritableKeyPath<SalarySettings, Bool>,
        member memberKeyPath: WritableKeyPath<FamilySalaryMember, Bool>
    ) -> Binding<Bool> {
        Binding(
            get: {
                guard let index = model.settings.familyMembers.firstIndex(where: { $0.id.uuidString == selectedTaxProfile }) else {
                    return model.settings[keyPath: setting]
                }
                return model.settings.familyMembers[index][keyPath: memberKeyPath]
            },
            set: { value in
                guard let index = model.settings.familyMembers.firstIndex(where: { $0.id.uuidString == selectedTaxProfile }) else {
                    model.settings[keyPath: setting] = value
                    return
                }
                model.settings.familyMembers[index][keyPath: memberKeyPath] = value
            }
        )
    }

    private func profileIntBinding(
        _ setting: WritableKeyPath<SalarySettings, Int>,
        member memberKeyPath: WritableKeyPath<FamilySalaryMember, Int>
    ) -> Binding<Int> {
        Binding(
            get: {
                guard let index = model.settings.familyMembers.firstIndex(where: { $0.id.uuidString == selectedTaxProfile }) else {
                    return model.settings[keyPath: setting]
                }
                return model.settings.familyMembers[index][keyPath: memberKeyPath]
            },
            set: { value in
                guard let index = model.settings.familyMembers.firstIndex(where: { $0.id.uuidString == selectedTaxProfile }) else {
                    model.settings[keyPath: setting] = value
                    return
                }
                model.settings.familyMembers[index][keyPath: memberKeyPath] = value
            }
        )
    }

    private func taxDoubleBinding(
        _ setting: WritableKeyPath<SalarySettings, Double>,
        member memberKeyPath: WritableKeyPath<FamilySalaryMember, Double>
    ) -> Binding<Double> {
        Binding(
            get: {
                guard let index = model.settings.familyMembers.firstIndex(where: { $0.id.uuidString == selectedTaxProfile }) else {
                    return model.settings[keyPath: setting]
                }
                return model.settings.familyMembers[index][keyPath: memberKeyPath]
            },
            set: { value in
                guard let index = model.settings.familyMembers.firstIndex(where: { $0.id.uuidString == selectedTaxProfile }) else {
                    model.settings[keyPath: setting] = value
                    return
                }
                model.settings.familyMembers[index][keyPath: memberKeyPath] = value
            }
        )
    }

    private func taxBoolBinding(
        _ setting: WritableKeyPath<SalarySettings, Bool>,
        member memberKeyPath: WritableKeyPath<FamilySalaryMember, Bool>
    ) -> Binding<Bool> {
        Binding(
            get: {
                guard let index = model.settings.familyMembers.firstIndex(where: { $0.id.uuidString == selectedTaxProfile }) else {
                    return model.settings[keyPath: setting]
                }
                return model.settings.familyMembers[index][keyPath: memberKeyPath]
            },
            set: { value in
                guard let index = model.settings.familyMembers.firstIndex(where: { $0.id.uuidString == selectedTaxProfile }) else {
                    model.settings[keyPath: setting] = value
                    return
                }
                model.settings.familyMembers[index][keyPath: memberKeyPath] = value
            }
        )
    }

    private var wishListSection: some View {
        SettingsCard(title: "愿望清单", subtitle: "", icon: "target") {
            ForEach($model.settings.wishList) { $wish in
                VStack(alignment: .leading, spacing: 7) {
                    HStack {
                        TextField("目标名称，例如：旅行 / 新电脑", text: $wish.name).textFieldStyle(.roundedBorder)
                        Button(role: .destructive) {
                            model.settings.wishList.removeAll { $0.id == wish.id }
                        } label: { Image(systemName: "trash").foregroundStyle(.secondary) }
                            .buttonStyle(.plain).help("删除目标")
                    }
                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("目标金额").font(.system(size: 9)).foregroundStyle(.secondary)
                            TextField("目标金额", value: $wish.targetAmount, format: .number.grouping(.automatic).precision(.fractionLength(0...2))).textFieldStyle(.roundedBorder)
                        }
                        VStack(alignment: .leading, spacing: 3) {
                            Text("已存金额").font(.system(size: 9)).foregroundStyle(.secondary)
                            TextField("已存金额", value: $wish.savedAmount, format: .number.grouping(.automatic).precision(.fractionLength(0...2))).textFieldStyle(.roundedBorder)
                        }
                    }
                    SalaryProgressBar(progress: wish.targetAmount > 0 ? min(1, max(0, wish.savedAmount / wish.targetAmount)) : 0,
                                      style: model.settings.progressBarStyle, trackColor: Color.secondary.opacity(0.16),
                                      fillColor: Color.accentColor, height: 6)
                    HStack {
                        Text(AppLocalization.string("完成", language: model.settings.language) + " \(wish.targetAmount > 0 ? Int(min(100, max(0, wish.savedAmount / wish.targetAmount * 100))) : 0)%")
                        Spacer()
                        Text(AppLocalization.string("还差", language: model.settings.language) + " ¥\(NumericFormatting.number(max(0, wish.targetAmount - wish.savedAmount)))")
                    }.font(.system(size: 10, weight: .medium, design: .rounded)).foregroundStyle(.secondary)
                }
                if wish.id != model.settings.wishList.last?.id { Divider() }
            }
            Button {
                model.settings.wishList.append(SalaryWish(name: AppLocalization.string("新目标", language: model.settings.language), targetAmount: 10000))
            } label: {
                Label("添加愿望目标", systemImage: "plus.circle.fill")
            }.buttonStyle(.borderless)
        }
    }

    private var aboutSection: some View {
        let info = Bundle.main.infoDictionary ?? [:]
        let version = info["CFBundleShortVersionString"] as? String ?? "—"
        let changelogURL = Bundle.main.url(forResource: "CHANGELOG", withExtension: "md")
        let changelog = changelogURL.flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? "暂时无法读取更新日志。"
        let versions = parsedChangelogVersions(from: changelog)
        let selectedVersion = selectedChangelogVersion
            ?? versions.first(where: { $0.version == version })?.version
            ?? versions.first?.version
        let selectedContent = versions.first(where: { $0.version == selectedVersion })?.content
        let groupedVersions = Dictionary(grouping: versions) { item in
            item.version.split(separator: ".").first.map(String.init) ?? "其他"
        }
        let majorVersions = groupedVersions.keys.sorted { lhs, rhs in
            if let left = Int(lhs), let right = Int(rhs) { return left > right }
            return Int(lhs) != nil
        }

        return VStack(alignment: .leading, spacing: 14) {
            SettingsCard(title: "薪资时钟", subtitle: "", icon: "info.circle") {
                HStack(spacing: 14) {
                    Image(nsImage: NSApplication.shared.applicationIconImage)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 52, height: 52)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Salary Clock").font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary)
                        Text("macOS 薪资与收入统计工具").font(.system(size: 10)).foregroundStyle(.tertiary)
                    }
                    Spacer()
                }
                Divider()
                HStack {
                    Label("版本号", systemImage: "tag")
                    Spacer()
                    Text("v\(version)").font(.system(size: 12, weight: .semibold, design: .rounded)).monospacedDigit()
                }
            }

            SettingsCard(title: "更新日志", subtitle: "", icon: "clock.arrow.circlepath") {
                if versions.isEmpty {
                    Text(changelog).font(.system(size: 12)).textSelection(.enabled)
                } else {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(majorVersions, id: \.self) { major in
                            let items = groupedVersions[major] ?? []
                            DisclosureGroup(
                                isExpanded: Binding(
                                    get: { expandedChangelogMajors.contains(major) },
                                    set: { expanded in
                                        if expanded {
                                            expandedChangelogMajors.insert(major)
                                            if let first = items.first, selectedVersion == nil {
                                                selectedChangelogVersion = first.version
                                            }
                                        } else {
                                            expandedChangelogMajors.remove(major)
                                        }
                                    }
                                )
                            ) {
                                VStack(alignment: .leading, spacing: 5) {
                                    ForEach(items, id: \.version) { item in
                                        Button {
                                            selectedChangelogVersion = item.version
                                            isChangelogTextExpanded = false
                                        } label: {
                                            HStack {
                                                Text("v\(item.version)")
                                                    .font(.system(size: 12, weight: selectedVersion == item.version ? .semibold : .regular, design: .rounded))
                                                    .monospacedDigit()
                                                if item.version == version {
                                                    Text("当前版本")
                                                        .font(.system(size: 10, weight: .medium))
                                                        .foregroundStyle(.green)
                                                }
                                                Spacer()
                                                if selectedVersion == item.version {
                                                    Image(systemName: "checkmark.circle.fill")
                                                        .foregroundStyle(Color.accentColor)
                                                }
                                            }
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 7)
                                            .background(selectedVersion == item.version ? Color.accentColor.opacity(0.10) : Color.clear,
                                                        in: RoundedRectangle(cornerRadius: 7))
                                            .contentShape(Rectangle())
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                                .padding(.leading, 8)
                            } label: {
                                HStack {
                                    Text(major == "其他" ? "其他版本" : "v\(major).x")
                                        .font(.system(size: 13, weight: .semibold))
                                    Spacer()
                                    Text("\(items.count) 个版本")
                                        .font(.system(size: 10))
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }
                    Divider()
                    if let selectedContent {
                        let entries = changelogEntries(from: selectedContent)
                        let numberedText = entries.enumerated().map { index, entry in
                            "\(index + 1).  \(entry)"
                        }.joined(separator: "\n\n")
                        VStack(alignment: .leading, spacing: 7) {
                            Text(numberedText)
                                .font(.system(size: 12))
                                .lineSpacing(3)
                                .lineLimit(isChangelogTextExpanded ? nil : 5)
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .overlay(alignment: .bottom) {
                                    if !isChangelogTextExpanded && entries.count > 5 {
                                        LinearGradient(
                                            colors: [Color(nsColor: .controlBackgroundColor).opacity(0), Color(nsColor: .controlBackgroundColor)],
                                            startPoint: .top,
                                            endPoint: .bottom
                                        )
                                        .frame(height: 30)
                                        .allowsHitTesting(false)
                                    }
                                }
                            if entries.count > 5 {
                                Button {
                                    withAnimation(.easeInOut(duration: 0.22)) {
                                        isChangelogTextExpanded.toggle()
                                    }
                                } label: {
                                    HStack(spacing: 4) {
                                        Text(isChangelogTextExpanded ? "收起" : "点击展开")
                                        Image(systemName: isChangelogTextExpanded ? "chevron.up" : "chevron.down")
                                            .font(.system(size: 9, weight: .semibold))
                                    }
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(Color.accentColor)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 5)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }

            SettingsCard(title: "支持开发者", subtitle: "", icon: "heart") {
                Text("如果薪资时钟对你有帮助，欢迎自愿打赏支持后续开发。")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                HStack(alignment: .top, spacing: 12) {
                    donationCode(title: "微信收款码", imageName: "WeChatDonation")
                    donationCode(title: "支付宝收款码", imageName: "AlipayDonation")
                }
                Text("打赏完全自愿，不影响任何功能使用。")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func donationCode(title: String, imageName: String) -> some View {
        VStack(spacing: 8) {
            Image(imageName)
                .resizable()
                .scaledToFit()
                .frame(width: 148, height: 220)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .accessibilityLabel(title)
            Text(title)
                .font(.system(size: 12, weight: .medium))
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private var configurationTransferSection: some View {
        SettingsCard(title: "配置导入与导出", subtitle: "", icon: "arrow.left.arrow.right") {
            HStack(spacing: 12) {
                Button {
                    showingConfigExporter = true
                } label: {
                    Label("导出配置", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(.bordered)
                Button {
                    showingConfigImporter = true
                } label: {
                    Label("导入配置", systemImage: "square.and.arrow.down")
                }
                .buttonStyle(.bordered)
                HelpPopover(
                    title: "配置文件说明",
                    message: "导出为 JSON 文件，可用于备份或迁移到另一台 Mac。包含薪资、工作时间、家庭成员、显示偏好、提醒和愿望清单。导入会覆盖当前配置，操作前建议先导出备份。历史加班记录、休息记录和 macOS 通知权限不包含在配置文件中。"
                )
            }
        }
    }

    private func changelogEntries(from content: String) -> [String] {
        content
            .components(separatedBy: .newlines)
            .compactMap { line -> String? in
                let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else { return nil }
                let digits = trimmed.prefix(while: { $0.isNumber })
                guard !digits.isEmpty else { return nil }
                let remainder = trimmed.dropFirst(digits.count)
                guard remainder.first == "." else { return nil }
                let entry = remainder.dropFirst().trimmingCharacters(in: .whitespaces)
                return entry.isEmpty ? nil : entry
            }
    }

    private func parsedChangelogVersions(from markdown: String) -> [(version: String, content: String)] {
        var sections: [(version: String, content: String)] = []
        var currentVersion: String?
        var currentLines: [String] = []

        func appendCurrent() {
            guard let currentVersion else { return }
            sections.append((version: currentVersion, content: currentLines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)))
        }

        for line in markdown.components(separatedBy: .newlines) {
            if line.hasPrefix("## ") {
                appendCurrent()
                let heading = String(line.dropFirst(3))
                currentVersion = heading.components(separatedBy: " — ").first?.trimmingCharacters(in: .whitespaces) ?? heading
                currentLines = []
            } else if currentVersion != nil {
                currentLines.append(line)
            }
        }
        appendCurrent()

        return sections.sorted { lhs, rhs in
            let left = lhs.version.split(separator: ".").compactMap { Int($0) }
            let right = rhs.version.split(separator: ".").compactMap { Int($0) }
            for index in 0..<max(left.count, right.count) {
                let l = index < left.count ? left[index] : 0
                let r = index < right.count ? right[index] : 0
                if l != r { return l > r }
            }
            return lhs.version > rhs.version
        }
    }

    private var privacySection: some View {
        SettingsCard(title: "隐私模式", subtitle: "", icon: "eye.slash") {
            HStack {
                Text("隐藏收入金额")
                HelpPopover(title: "隐私模式", message: "开启后，悬浮窗和桌面 Widget 中的本人及家庭成员收入金额均显示为遮罩，包括今日、本周、本月、时薪、日薪、秒薪和年薪；工作进度百分比与时间仍正常显示。也可点击悬浮窗上的眼睛按钮快速切换。")
                Spacer()
                Toggle("隐藏收入金额", isOn: $model.settings.privacyMode).labelsHidden().toggleStyle(.switch)
            }
        }
    }

    private var reminderSection: some View {
        SettingsCard(title: "下班提醒", subtitle: "", icon: "bell") {
            HStack {
                Text("启用下班提醒")
                HelpPopover(title: "下班提醒", message: "开启后每天在设定的时分发送 macOS 系统通知。需要允许薪资时钟发送通知；提醒时间独立于工作时间，不会随上下班时间自动改变。未收到通知时可使用测试通知检查权限。")
                Spacer()
                Toggle("启用下班提醒", isOn: $model.settings.afterWorkReminderEnabled)
                    .labelsHidden().toggleStyle(.switch)
            }
            HStack {
                Text("提醒时间")
                Spacer()
                TextField("时", value: clampedIntegerBinding($model.settings.afterWorkReminderHour, range: 0...23), format: .number.precision(.fractionLength(0)))
                    .textFieldStyle(.roundedBorder).multilineTextAlignment(.center).frame(width: 54)
                Text(":").foregroundStyle(.secondary)
                TextField("分", value: clampedIntegerBinding($model.settings.afterWorkReminderMinute, range: 0...59), format: .number.precision(.fractionLength(0)))
                    .textFieldStyle(.roundedBorder).multilineTextAlignment(.center).frame(width: 54)
            }
            HStack(spacing: 10) {
                Button("发送测试通知") { model.sendTestReminder() }
                    .buttonStyle(.bordered).controlSize(.small)
                Text(model.reminderStatus)
                    .font(.system(size: 10)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var scheduleSection: some View {
        SettingsCard(title: "每周工作制度", subtitle: "", icon: "calendar") {
            HStack(spacing: 8) {
                Image(systemName: "person.crop.circle.fill").foregroundStyle(.tint)
                Text("正在设置：\(selectedProfileName)").font(.system(size: 11, weight: .semibold))
                Spacer()
            }
            HStack {
                HStack(spacing: 3) {
                    Text("每周工作制度")
                    Text("*").foregroundStyle(.red).fontWeight(.bold)
                }
                Spacer()
                Picker("每周工作制度", selection: schedulePreset) {
                    Text("双休").tag("双休")
                    Text("单休").tag("单休")
                    Text("自定义").tag("自定义")
                }
                .labelsHidden().frame(width: 112)
            }
            HStack(spacing: 6) {
                ForEach([(2,"一"),(3,"二"),(4,"三"),(5,"四"),(6,"五"),(7,"六"),(1,"日")], id: \.0) { day, label in
                    let selected = profileWorkdays.wrappedValue.contains(day)
                    Button {
                        var days = profileWorkdays.wrappedValue
                        if selected { days.remove(day) }
                        else { days.insert(day) }
                        profileWorkdays.wrappedValue = days
                    } label: {
                        Text(LocalizedStringKey(label)).font(.system(size: 12, weight: .medium))
                            .frame(maxWidth: .infinity).frame(height: 29)
                            .foregroundStyle(selected ? Color.white : Color.secondary)
                            .background(selected ? Color.accentColor : Color.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 7))
                    }
                    .buttonStyle(.plain)
                }
            }
            HStack {
                Label("中国法定节假日及调休", systemImage: "calendar.badge.clock")
                HelpPopover(title: "节假日与调休", message: "开启后，内置官方节假日和周末补班安排优先于每位成员的每周工作日规则。目前内置 2026、2027 年安排；关闭后只按每位成员自己选择的星期计算。")
                Spacer()
                Toggle("中国法定节假日及调休", isOn: $model.settings.useChinaHolidayCalendar)
                    .labelsHidden().toggleStyle(.switch)
            }
        }
    }

    private var displaySection: some View {
        VStack(alignment: .leading, spacing: 14) {
            SettingsCard(title: "主显示", subtitle: "", icon: "rectangle.on.rectangle") {
                HStack(spacing: 8) {
                    Text("主显示内容")
                    HelpPopover(title: "主显示内容", message: "选择悬浮窗和桌面 Widget 的主要指标。金额模式以今日已赚金额为主、进度为辅；进度模式以今日工作进度为主、今日金额为辅。")
                    Spacer()
                    Picker("主显示内容", selection: $model.settings.mode) {
                        ForEach(DisplayMode.allCases, id: \.self) { Text(LocalizedStringKey($0.rawValue)).tag($0) }
                    }
                    .labelsHidden().pickerStyle(.segmented).frame(width: 170)
                }
                Divider()
                HStack {
                    Text("金额小数位")
                    HelpPopover(title: "金额小数位", message: "控制悬浮窗和桌面 Widget 中金额的显示精度，范围为 0–6 位；不会改变实际计算结果。")
                    Spacer()
                    decimalPicker(selection: $model.settings.decimals, range: 0...6)
                }
                HStack {
                    Text("百分比小数位")
                    HelpPopover(title: "百分比小数位", message: "控制进度百分比的显示精度，范围为 0–4 位，与金额小数位独立设置。")
                    Spacer()
                    decimalPicker(selection: $model.settings.percentDecimals, range: 0...4)
                }
            }

            SettingsCard(title: "窗口行为", subtitle: "", icon: "macwindow") {
                LazyVGrid(columns: [GridItem(.flexible(), alignment: .leading), GridItem(.flexible(), alignment: .leading)], alignment: .leading, spacing: 12) {
                    displayBehaviorToggle("紧凑悬浮模式", icon: "rectangle.compress.vertical", isOn: $model.settings.compactMode,
                        help: "平时只显示核心收入和进度；鼠标移入时展开详情，移出后收起。点击挂件可固定展开。")
                    displayBehaviorToggle("锁定挂件位置", icon: "lock", isOn: $model.settings.windowLocked,
                        help: "开启后禁止拖动窗口；也可以使用挂件上的锁形按钮切换。")
                    displayBehaviorToggle("始终置顶", icon: "pin", isOn: $model.settings.alwaysOnTop,
                        help: "开启后挂件显示在其他普通应用窗口上方；关闭时位于桌面层级。挂件只显示在当前桌面空间。")
                }
            }

            SettingsCard(title: "动画与进度", subtitle: "", icon: "chart.bar.xaxis") {
                HStack {
                    Text("数字变化动画")
                    Spacer()
                    Picker("数字变化动画", selection: $model.settings.numberAnimation) {
                        ForEach(NumberAnimationStyle.allCases, id: \.self) { Text(LocalizedStringKey($0.rawValue)).tag($0) }
                    }
                    .labelsHidden().frame(width: 140)
                }
                Divider()
                HStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 7) {
                        Text("进度条样式").font(.system(size: 12, weight: .medium))
                        Picker("进度条样式", selection: $model.settings.progressBarStyle) {
                            ForEach(ProgressBarStyle.allCases) { style in Text(LocalizedStringKey(style.rawValue)).tag(style) }
                        }
                        .labelsHidden().frame(width: 140)
                    }
                    Spacer(minLength: 12)
                    VStack(alignment: .leading, spacing: 7) {
                        Text("效果预览").font(.system(size: 10)).foregroundStyle(.secondary)
                        SalaryProgressBar(progress: 0.68, style: model.settings.progressBarStyle,
                                          trackColor: Color.secondary.opacity(0.20), fillColor: .accentColor, height: 12)
                            .frame(width: 190, height: 16)
                    }
                }
                if model.settings.showWorkDuration {
                    Divider()
                    HStack {
                        Text("时间显示格式")
                        Spacer()
                        Picker("时间显示格式", selection: $model.settings.durationDisplay) {
                            ForEach(DurationDisplay.allCases) { item in Text(LocalizedStringKey(item.rawValue)).tag(item) }
                        }
                        .labelsHidden().frame(width: 140)
                    }
                    displayBehaviorToggle("沙漏动画", icon: "hourglass", isOn: $model.settings.hourglassAnimationEnabled,
                        help: "在已工作 / 剩余时间旁显示动态沙漏。")
                }
            }

            SettingsCard(title: "显示项目", subtitle: "", icon: "list.bullet.rectangle") {
                LazyVGrid(columns: [GridItem(.flexible(), alignment: .leading), GridItem(.flexible(), alignment: .leading)], alignment: .leading, spacing: 10) {
                    DisplayToggle(title: "今日进度", icon: "chart.bar", isOn: $model.settings.showProgress)
                    DisplayToggle(title: "已工作 / 剩余", icon: "hourglass", isOn: $model.settings.showWorkDuration)
                    DisplayToggle(title: "本周累计", icon: "calendar.day.timeline.left", isOn: $model.settings.showWeekEarned)
                    DisplayToggle(title: "本月累计", icon: "calendar", isOn: $model.settings.showMonthEarned)
                    DisplayToggle(title: "时薪", icon: "clock", isOn: $model.settings.showHourlyRate)
                    DisplayToggle(title: "日薪", icon: "sun.max", isOn: $model.settings.showDailyRate)
                    HStack(spacing: 7) {
                        DisplayToggle(title: "秒薪", icon: "timer", isOn: $model.settings.showSecondRate)
                        if model.settings.showSecondRate {
                            decimalPicker(selection: $model.settings.secondRateDecimals, range: 0...6).frame(width: 72)
                        }
                    }
                    DisplayToggle(title: "年薪", icon: "calendar", isOn: $model.settings.showAnnualSalary)
                }
            }
        }
    }

    private func displayBehaviorToggle(_ title: String, icon: String, isOn: Binding<Bool>, help: String) -> some View {
        HStack(spacing: 7) {
            Image(systemName: icon).foregroundStyle(.secondary).frame(width: 16)
            Text(LocalizedStringKey(title)).font(.system(size: 11, weight: .medium))
            HelpPopover(title: title, message: help)
            Spacer(minLength: 4)
            Toggle(LocalizedStringKey(title), isOn: isOn).labelsHidden().toggleStyle(.switch).controlSize(.small)
        }
        .padding(.vertical, 4)
    }

    private var manualSection: some View {
        SettingsCard(title: "使用指南", subtitle: "", icon: "book.closed") {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("搜索功能，例如：双休、沙漏、隐私、成员", text: $manualSearch)
                    .textFieldStyle(.plain)
                if !manualSearch.isEmpty {
                    Button { manualSearch = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }
                        .buttonStyle(.plain)
                }
            }
            .padding(10)
            .background(Color.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 9))

            let articles: [(String, String, String, String)] = [
                ("首次使用与自动保存", "开始使用、设置、保存、菜单栏、快捷键", "首次打开设置时会显示“首次使用引导”。红色 * 表示必填：月薪、每周工作日、上班时间和下班时间；每周至少选择一个工作日。午休、年终奖、税后参数和提醒可按需填写。所有设置修改后立即保存，不需要点击保存按钮。设置窗口可调整大小，内容区域可独立滚动；关闭设置窗口不会退出应用。通过菜单栏图标或应用菜单可隐藏、恢复挂件。Option + Command + H 可快速隐藏或恢复挂件，Command + , 可打开或关闭设置。", "建议首次使用先填写月薪、工作日和上下班时间；如有固定午休，再开启午休并设置时段，最后检查挂件金额是否符合预期。"),
                ("当前工作评分", "工作评分、工作性价比、综合评分、通勤、年假、居家办公、领导、同事、职业发展、学历、院校层次、全日制、非全日制、国家开放大学、自学考试、工作年限、城市、家乡、班车、食堂、住房、加班、待命、雷达图、报告导出", "进入“工作评分”查看当前工作的综合评价。月薪、年终奖、工作日、上下班时间和午休自动读取当前薪资配置；个人资料可填写年龄、学历层次、院校层次、学习形式（全日制、非全日制研究生、成人教育（成考/函授/业余）、国家开放大学、自学考试等）、工作年限、岗位级别和行业；工作地点可填写城市、城市层级、是否家乡就业、住房支出和住房补贴；工作条件可填写通勤、居家办公、年假、带薪病假、每周加班与待命，并记录班车交通节省、额外耗时及食堂餐费节省。另可评价合同类型、社保公积金合规、工资发放、管理、团队、环境、成长、自主性和技能可迁移性。页面按资料类别分组排布；数字输入在输入到合法范围内时即时更新评分，失焦或提交时统一校验。月住房支出允许明确填写 0 元；资料完善度按字段值有效性计算，数值 0、布尔 false 和合法默认选项均为有效填写；只有必填文本为空、学习形式未指定或月薪无效等情况才计为待完善。参考年薪是可选项；选择无班车/无食堂后无需填写对应金额。点击“查看待完善项”可查看缺少的资料。页面展示六维评分雷达图、权重、经济价值拆解、按六类加权统计的资料完善度，并可展开查看待完善项和导出 HTML 完整报告，使用浏览器打印为 PDF。年龄、学历、院校层次、学习形式、工作年限、本公司年限、岗位级别和行业参与职业发展维度计分；工作城市名称与城市层级参与地域适配评分；公司类型参与稳定保障维度计分。数字输入在合法范围内即时更新评分；未填写市场参考年薪时，薪酬维度按折算时薪分档。评价保存在本机，不上传服务器，也不随薪资配置导入/导出。该功能为启发式参考模型，不是劳动市场排名或客观职业结论；由于问卷和报告较复杂，仅放在设置页，不占用悬浮窗和桌面 Widget 空间。", "先填写城市、工作年限、通勤、住房支出和每周加班/待命，再按实际情况填写班车、食堂节省金额及保障评价；如有可靠的同城同岗薪资数据，填写参考年薪后再看薪酬竞争力。"),
                ("本人薪资与主显示", "月薪、年终奖、金额、进度、主显示内容", "进入“薪资与家庭 → 薪资计算”填写当前人员月薪和年终奖。年终奖计入年薪展示，不参与今日收入、日薪和时薪。主显示内容现位于“桌面显示 → 主显示”，选择“金额”时，主数字显示今日已赚金额，进度作为辅助信息；选择“进度”时，主数字显示今日工作进度百分比，今日金额作为辅助信息，不会重复显示第二份进度。", "想优先看收入，选择“金额”；想优先看今天完成了多少工作时间，选择“进度”。"),
                ("金额与百分比精度", "金额小数位、百分比小数位、数字精度", "在“桌面显示 → 主显示”分别设置金额小数位和百分比小数位。金额支持 0–6 位，百分比支持 0–4 位，两项互不影响；设置会同步影响挂件中对应数字。", "例如金额设为 2 位、百分比设为 1 位，金额显示 ¥1,234.50，进度显示 68.2%；金额和统计数字会自动使用千位分隔符。"),
                ("每周工作制度", "双休、单休、自定义、工作日、星期", "在“薪资与家庭 → 每周工作制度”选择双休、单休或自定义。双休默认周一至周五工作；单休默认周一至周六工作；自定义可逐一勾选星期。工作制度决定哪些日期参与计薪。", "如实行周三休息、周日上班，选择自定义并勾选实际工作日。"),
                ("法定节假日与调休", "中国节假日、节日、补班、调休、日历", "开启“中国法定节假日及调休”后，内置官方节假日和补班安排优先于每周工作制度；关闭后仅按每周工作日计算。目前内置 2026、2027 年安排，其他年份按每周工作制度处理。", "例如周一至周五双休规则下，法定节假日会按休息日处理，官方周末补班日会按工作日计薪。"),
                ("上下班与午休时间", "上班时间、下班时间、午休、有效工时", "在“薪资与家庭 → 工作时间”设置当前人员的上班和下班时间，以及午休开始、结束时间。启用午休后，午休区间才会从每日有效计薪工时中扣除；没有固定午休时可关闭开关。工作时长、今日进度和收入会按有效工时计算。家庭成员可分别设置自己的时间。当前不支持跨午夜班次。", "上班、下班和午休的小时、分钟均可直接键盘输入，不必逐项翻找选择器；小时范围为 0–23，分钟范围为 0–59。例如 09:00–18:00、12:00–13:00 午休，每日有效工作时间为 8 小时。"),
                ("税后工资估算", "税后、社保、公积金、缴费基数、专项附加扣除、个税", "在“薪资与家庭 → 税后工资”开启“使用税后工资计算收入”。按工资单分别填写社保、公积金缴费基数和个人缴费比例，并填写每月专项附加扣除合计。页面会展示预计个人缴费、预计税后月薪和预计月度个税。该结果为估算，实际个税受累计预扣、其他收入及扣除影响；不确定的专项附加扣除可先填 0。", "社保和公积金基数不一定相同，应按工资单或官方账户数据分别填写，不要直接把到手工资当缴费基数。"),
                ("家庭成员管理", "添加成员、删除成员、成员姓名、家庭收入", "在“薪资与家庭 → 家庭成员”添加成员并修改姓名。每位成员有独立月薪、年终奖、工作日、上下班、可选午休及税后参数。切换页面顶部人员标签即可编辑对应人员；删除成员会移除该成员配置。桌面挂件展开后可查看家庭收入列表；桌面 Widget 的“超大”尺寸会同时展示本人及全部家庭成员的今日收入、进度和各自上下班时间。展开成员详情时窗口会自动测量内容高度，并在屏幕可视区域内调整窗口尺寸，避免首次展开时内容被裁切。", "先添加成员，再切换到成员标签设置其薪资和工作时间；不要误以为切换人员会覆盖本人设置。"),
                ("数字千位分隔与直接输入", "千位分隔、逗号、金额格式、数字输入、键盘输入", "收入、薪资、税费、累计金额和百分比等数值展示统一采用千位分隔，例如 12345.67 显示为 12,345.67。金额、工资、缴费基数、比例、愿望金额和休息估算分钟数等可编辑数值支持键盘直接输入；步进器仅作为辅助调整方式。日期、时钟和时长不使用千位分隔。", "金额较大时可直接输入 120000，而界面会按 120,000 展示；不需要连续点击加减按钮。"),
                ("进度条样式", "进度条、样式、渐变、分段、圆角、细线", "进入“桌面显示 → 动画与进度”，可选择圆角实心、渐变、分段或细线。样式选择会自动保存，并同步应用于悬浮窗、家庭成员进度、愿望清单进度和桌面 Widget。", "喜欢简洁显示可选细线；希望更明显区分完成比例可选分段或渐变。"),
                ("桌面统计项目", "今日进度、已工作、剩余、本周累计、本月累计、时薪、日薪、秒薪、年薪", "在“桌面显示”逐项开启或关闭统计。可控制今日进度、已工作/剩余时间、本周累计、本月累计、时薪、日薪、秒薪和年薪是否展示。开启秒薪后可单独设置秒薪小数位，默认 4 位，范围 0–6 位；不影响金额、时薪和日薪精度。关闭不需要的项目可缩短挂件高度；家庭成员详情遵循相同统计开关。", "只关心今日收入时，可关闭本周、本月、时薪、日薪等项目，让挂件更简洁。"),
                ("工作时长格式与沙漏", "时分秒、时分、沙漏动画、倒计时", "开启“已工作 / 剩余”后，可选择“时分秒”或“时分”。开启“沙漏动画”会在已工作/剩余时间旁显示动态沙漏；关闭后只显示时间文字。", "需要精确观察秒级变化时选择时分秒；不需要秒级信息时选择时分。"),
                ("窗口层级与始终置顶", "桌面显示、普通窗口、始终置顶、覆盖其他应用、设置窗口", "在“桌面显示 → 窗口行为”配置悬浮挂件层级。默认关闭时，普通应用窗口会显示在挂件前方；开启后挂件保持在其他普通应用窗口上方。挂件只属于当前桌面空间，不会自动出现在所有桌面空间。设置窗口本身使用普通窗口层级，切换到其他应用后会自然后置，不会强制覆盖前台应用。设置即时生效，无需重启。", "日常办公建议关闭挂件置顶；需要随时查看收入时再开启。"),
                ("紧凑模式与展开", "紧凑模式、鼠标悬停、点击展开、收起", "在“桌面显示”开启“紧凑悬浮模式”。挂件默认收起，鼠标移入后根据挂件所在屏幕的垂直位置自动选择展开方向：位于屏幕下半区时向上展开，位于上半区时向下展开，避免详情超出屏幕边缘；移出后自动收起。点击紧凑挂件可固定展开，再次点击可切换。展开状态下可通过收起图标恢复紧凑显示。", "适合长期放在屏幕边缘：平时只显示核心收入，查看统计时将鼠标移入。"),
                ("拖动与位置锁定", "拖动、移动、锁定、解锁、窗口位置", "未锁定时，拖动挂件顶部左侧的文字区域即可移动窗口；右侧锁定、隐私和设置按钮仍可正常点击。点击挂件上的锁形按钮，或在“桌面显示”开启“锁定挂件位置”，即可禁止拖动；再次解锁后恢复拖动。位置会随窗口移动保存。", "将挂件拖到屏幕合适位置后点击锁形按钮，避免误触移动。"),
                ("数字变化动画", "数字滚动、平滑淡变、动画", "在“桌面显示 → 动画与进度”选择“数字滚动”或“平滑淡变”。前者以数字滚动方式呈现收入变化，后者使用淡入淡出过渡。", "偏好稳定、柔和视觉效果时选择平滑淡变；希望突出金额实时变化时选择数字滚动。"),
                ("愿望清单", "愿望、目标金额、已存金额、完成进度", "进入“提醒与目标 → 愿望清单”，添加目标名称、目标金额和已存金额。后续可修改已存金额，应用会根据已存金额与目标金额计算完成进度；不再需要的目标可删除。", "例如添加“旅行基金”，目标金额 10000 元，已存 3500 元，完成进度为 35%。"),
                ("下班提醒与系统通知", "下班提醒、提醒时间、通知权限、测试通知", "进入“提醒与目标 → 下班提醒”，开启提醒并设置每天的提醒时、分。首次使用需要允许 macOS 通知权限；可点击“发送测试通知”检查系统是否正常投递。提醒时间独立于下班时间；应用会校验系统是否保留定时任务，并在重新激活时重新配置。", "如果没有收到提醒，先发送测试通知，再检查 macOS“系统设置 → 通知”中的薪资时钟权限和设置页的定时任务状态。"),
                ("隐私模式", "隐私、隐藏金额、遮罩、眼睛按钮", "在“通用设置 → 隐私模式”开启隐私模式，或点击挂件上的眼睛按钮快速切换。隐私模式会遮挡本人和家庭成员的收入金额，包括今日、本周、本月、时薪和日薪等金额；工作进度百分比和时间仍可见。", "屏幕共享或演示时开启隐私模式；结束后可再次点击眼睛按钮恢复金额。"),
                ("主题与背景透明度", "主题、深空、纸感、霓虹、海盐蓝、日落橙、石墨灰、透明度", "进入“通用设置 → 外观”选择深空、纸感、霓虹、海盐蓝、日落橙或石墨灰主题，并拖动背景透明度滑块调整挂件背景。设置立即生效并自动保存。", "深色桌面可选择深空或石墨灰；希望浅色外观可选择纸感。"),
                ("界面语言", "语言、简体中文、繁体中文、English", "在“通用设置 → 外观”选择简体中文、繁体中文或 English。设置页、桌面挂件、菜单栏和系统通知会跟随语言切换。", "切换语言后无需重启，界面会自动应用所选语言。"),
                ("摸鱼统计与预估休息", "摸鱼、休息、今日预估休息、每日估算、实际记录、手动记录、有效工时", "在“摸鱼设置”开启统计后，可按类型设置每日预估分钟数，并在悬浮窗或设置页手动记录休息。悬浮窗的实时计时在打开“开始休息”菜单和选择休息类型期间也会持续运行，不会因此暂停收入金额或进度。今日预估休息按类型分别比较每日估算与实际记录，取较大值后汇总，不重复相加。例如上厕所设置 60 分钟、手动记录 30 分钟，计入 60 分钟；实际记录达到 90 分钟时计入 90 分钟。WidgetKit 中尺寸适用的组件也从 App Group 读取休息记录和进行中的休息状态；休息或加班记录变化后会请求刷新。", "每日预估用于日常统计；实际记录高于预估时按实际时长显示，低于预估时仍按预估显示。"),
                ("下班与加班记录", "下班、继续加班、结束加班、加班时长、加班记录", "到达计划下班时间后，悬浮窗提供“下班”和“继续加班”两个操作。点击“下班”结束当天工作；点击“继续加班”才开始累计加班时间，结束时点击“结束加班”保存本次实际起止时间。记录保存在本机，供后续周、月、年统计和报表导出使用；当前版本尚未提供报表导出界面。", "没有加班时点击“下班”；仍在工作时点击“继续加班”，结束工作后点击“结束加班”。"),
                ("薪资计算口径与限制", "日薪、时薪、秒薪、今日收入、本周、本月、加班", "日薪按月薪除以当月计薪工作日计算；时薪按日薪除以每日有效工时计算；今日收入按今日有效工作进度估算。本周和本月累计包含已完成工作日收入及今天的实时进度，启用午休时该时段不计薪；关闭午休时按完整上下班时段计算。当前只记录加班时长和起止时间，不计算加班费；请假扣薪和年终奖个税也未单独计算，不支持跨午夜班次。", "若实际工资包含加班费、绩效或请假扣款，挂件数值应视为按当前规则计算的估算值，而不是工资单结算金额。"),
                ("WidgetKit 桌面小组件", "Widget、桌面小组件、小中大、App Group、数据刷新、手动刷新、AppIntent、摸鱼记录", "项目包含 WidgetKit 小、中、大、超大尺寸组件源码。主程序将薪资配置、休息记录、进行中的休息和加班状态合并为 App Group 内的一份 JSON 快照并原子写入；Widget 每次生成时间线时读取同一份快照。桌面 Widget 和悬浮窗均不提供手动刷新按钮；主程序在配置、休息或加班记录变化时自动写入完整快照并请求 WidgetKit 更新。已工作、剩余及加班时长使用系统动态计时文本；收入金额、工作百分比和进度条由组件内 TimelineView 按当前时间重新计算。系统可能节流实际更新频率，不保证每秒必达。若共享容器或快照读取失败，扩展会记录诊断日志并安全回退到默认值。", "WidgetKit 的实际刷新时机由 macOS 系统调度，可能延迟；当前不提供手动刷新入口。若长期未同步，检查主程序与扩展是否使用同一签名团队和 App Group。"),
                ("设置迁移与数据保存", "自动保存、本地配置、旧版本、迁移、备份", "设置更改会自动保存到本地配置，无需手动保存。应用升级时会为新增配置字段补齐默认值，并迁移旧版本家庭成员的工作日和工作时间配置。重新安装或迁移设备前，建议先备份应用本地配置数据。", "升级后若发现人员工作时间不符合预期，检查本人和各家庭成员的独立设置。"),
                ("配置导入与导出", "配置备份、JSON、导入配置、导出配置、迁移设备", "进入“通用设置 → 配置导入与导出”，可将当前薪资、工作时间、家庭成员、显示偏好、提醒和愿望清单导出为 JSON 文件，也可以选择 JSON 文件导入。导入前会要求确认并覆盖当前配置；历史加班记录、休息记录和 macOS 通知权限不包含在配置文件中。", "更换 Mac 或重装应用前先导出配置；在新设备选择导入并确认即可恢复配置。导入前建议先备份当前配置。")
            ]
            let filtered = articles.filter { manualSearch.isEmpty || ($0.0 + $0.1 + $0.2 + $0.3).localizedCaseInsensitiveContains(manualSearch) }
            let categoryByTitle: [String: String] = [
                "首次使用与自动保存": "快速入门",
                "当前工作评分": "薪资与考勤", "本人薪资与主显示": "薪资与考勤", "金额与百分比精度": "薪资与考勤",
                "每周工作制度": "薪资与考勤", "法定节假日与调休": "薪资与考勤",
                "上下班与午休时间": "薪资与考勤", "税后工资估算": "薪资与考勤",
                "家庭成员管理": "薪资与考勤", "薪资计算口径与限制": "薪资与考勤",
                "数字千位分隔与直接输入": "薪资与考勤",
                "进度条样式": "悬浮窗与桌面显示", "桌面统计项目": "悬浮窗与桌面显示",
                "工作时长格式与沙漏": "悬浮窗与桌面显示", "窗口层级与始终置顶": "悬浮窗与桌面显示",
                "紧凑模式与展开": "悬浮窗与桌面显示", "拖动与位置锁定": "悬浮窗与桌面显示",
                "数字变化动画": "悬浮窗与桌面显示", "隐私模式": "悬浮窗与桌面显示",
                "主题与背景透明度": "个性化与数据管理", "界面语言": "个性化与数据管理",
                "设置迁移与数据保存": "个性化与数据管理", "配置导入与导出": "个性化与数据管理",
                "愿望清单": "休息、提醒与目标", "下班提醒与系统通知": "休息、提醒与目标",
                "摸鱼统计与预估休息": "休息、提醒与目标", "下班与加班记录": "休息、提醒与目标",
                "WidgetKit 桌面小组件": "桌面组件与同步"
            ]
            let manualCategoryNames = ["快速入门", "薪资与考勤", "悬浮窗与桌面显示", "休息、提醒与目标", "桌面组件与同步", "个性化与数据管理"]
            let groupedArticles = Dictionary(grouping: filtered) { categoryByTitle[$0.0] ?? "其他" }
            if filtered.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").font(.system(size: 22)).foregroundStyle(.tertiary)
                    Text("没有找到相关内容").font(.system(size: 12, weight: .medium))
                    Text("试试其他关键词或缩短搜索词").font(.system(size: 10)).foregroundStyle(.secondary)
                }.frame(maxWidth: .infinity).padding(.vertical, 24)
            } else {
                ForEach(manualCategoryNames.filter { groupedArticles[$0] != nil }, id: \.self) { category in
                    let items = groupedArticles[category] ?? []
                    DisclosureGroup(
                        isExpanded: Binding(
                            get: { manualSearch.isEmpty ? expandedManualCategories.contains(category) : true },
                            set: { expanded in
                                if expanded { expandedManualCategories.insert(category) }
                                else { expandedManualCategories.remove(category) }
                            }
                        )
                    ) {
                        VStack(alignment: .leading, spacing: 7) {
                            ForEach(items, id: \.0) { article in
                                DisclosureGroup {
                                    VStack(alignment: .leading, spacing: 8) {
                                        Text(article.2)
                                            .font(.system(size: 11))
                                            .fixedSize(horizontal: false, vertical: true)
                                        Label(article.3, systemImage: "lightbulb")
                                            .font(.system(size: 10))
                                            .foregroundStyle(Color.accentColor)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                    .padding(.top, 5)
                                } label: {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(article.0).font(.system(size: 12, weight: .medium))
                                        Text(article.1).font(.system(size: 9)).foregroundStyle(.secondary).lineLimit(1)
                                    }
                                    .padding(.vertical, 3)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Color.primary.opacity(0.025), in: RoundedRectangle(cornerRadius: 8))
                            }
                        }
                        .padding(.top, 7)
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: manualCategoryIcon(category))
                                .foregroundStyle(Color.accentColor)
                                .frame(width: 18)
                            Text(category).font(.system(size: 13, weight: .semibold))
                            Spacer()
                            Text("\(items.count) 项").font(.system(size: 10)).foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 5)
                    }
                    .padding(.vertical, 3)
                    if category != manualCategoryNames.filter({ groupedArticles[$0] != nil }).last {
                        Divider()
                    }
                }
            }
        }
    }

    private func manualCategoryIcon(_ category: String) -> String {
        switch category {
        case "快速入门": return "flag"
        case "薪资与考勤": return "yensign.circle"
        case "悬浮窗与桌面显示": return "rectangle.on.rectangle"
        case "休息、提醒与目标": return "bell.badge"
        case "桌面组件与同步": return "square.grid.2x2"
        default: return "slider.horizontal.3"
        }
    }

    private var appearanceSection: some View {
        SettingsCard(title: "外观", subtitle: "", icon: "paintpalette") {
            HStack {
                Text("界面语言")
                Spacer()
                Picker("界面语言", selection: $model.settings.language) {
                    ForEach(AppLanguage.allCases) { language in
                        Text(LocalizedStringKey(language.title)).tag(language)
                    }
                }
                .labelsHidden().frame(width: 145)
            }
            Divider()
            HStack {
                Text("主题")
                Spacer()
                Picker("主题", selection: $model.settings.theme) {
                    ForEach(WidgetTheme.allCases, id: \.self) { Text(LocalizedStringKey($0.rawValue)).tag($0) }
                }
                .labelsHidden().frame(width: 145)
            }
            HStack(spacing: 10) {
                Text("背景透明度")
                Slider(value: $model.settings.windowOpacity, in: 0.55...1.0, step: 0.05)
                Text("\(Int(model.settings.windowOpacity * 100))%")
                    .font(.system(size: 11, design: .rounded).monospacedDigit())
                    .foregroundStyle(.secondary).frame(width: 38, alignment: .trailing)
            }
        }
    }

    private func decimalPicker(selection: Binding<Int>, range: ClosedRange<Int>) -> some View {
        Picker("小数位", selection: selection) {
            ForEach(range, id: \.self) { Text("\($0) 位").tag($0) }
        }
        .labelsHidden().frame(width: 95)
    }

    @ViewBuilder
    private func timeField(_ title: String, hour: Binding<Int>, minute: Binding<Int>) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(LocalizedStringKey(title)).font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
            HStack(spacing: 5) {
                TextField("时", value: clampedIntegerBinding(hour, range: 0...23), format: .number.precision(.fractionLength(0)))
                    .textFieldStyle(.roundedBorder).multilineTextAlignment(.center).frame(maxWidth: .infinity)
                Text(":").foregroundStyle(.secondary)
                TextField("分", value: clampedIntegerBinding(minute, range: 0...59), format: .number.precision(.fractionLength(0)))
                    .textFieldStyle(.roundedBorder).multilineTextAlignment(.center).frame(maxWidth: .infinity)
            }
        }
    }

    private func clampedIntegerBinding(_ source: Binding<Int>, range: ClosedRange<Int>) -> Binding<Int> {
        Binding(
            get: { min(range.upperBound, max(range.lowerBound, source.wrappedValue)) },
            set: { source.wrappedValue = min(range.upperBound, max(range.lowerBound, $0)) }
        )
    }

}

struct SettingsCard<Content: View>: View {
    let title: String
    let subtitle: String
    let icon: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(alignment: .top, spacing: 11) {
                Image(systemName: icon).font(.system(size: 15, weight: .semibold)).foregroundStyle(.tint)
                    .frame(width: 36, height: 36)
                    .background(Color.accentColor.opacity(0.10), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                Text(LocalizedStringKey(title)).font(.system(size: 14, weight: .semibold))
                Spacer(minLength: 0)
            }
            Rectangle().fill(Color.primary.opacity(0.055)).frame(height: 1)
            content.frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.78), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 15).stroke(Color.primary.opacity(0.065), lineWidth: 1))
        .shadow(color: .black.opacity(0.015), radius: 3, y: 1)
    }
}

private struct ToggleRow<Help: View>: View {
    let title: String
    let subtitle: String
    @Binding var isOn: Bool
    @ViewBuilder let help: Help

    var body: some View {
        HStack(spacing: 8) {
            Text(LocalizedStringKey(title)).font(.system(size: 12, weight: .medium))
            help
            Spacer()
            Toggle(LocalizedStringKey(title), isOn: $isOn).labelsHidden().toggleStyle(.switch).controlSize(.small)
        }
    }
}

private struct DisplayToggle: View {
    let title: String
    let icon: String
    @Binding var isOn: Bool

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 15)
            Text(LocalizedStringKey(title))
                .font(.system(size: 11, weight: .medium))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
            Spacer(minLength: 3)
            Toggle(LocalizedStringKey(title), isOn: $isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
                .fixedSize()
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 8))
        .contentShape(RoundedRectangle(cornerRadius: 8))
    }
}

struct HelpPopover: View {
    let title: String
    let message: String
    @State private var isPresented = false

    var body: some View {
        Button { isPresented.toggle() } label: {
            Image(systemName: "questionmark.circle")
                .font(.system(size: 14)).foregroundStyle(.secondary)
        }
        .buttonStyle(.plain)
        .popover(isPresented: $isPresented, arrowEdge: .top) {
            VStack(alignment: .leading, spacing: 7) {
                Text(LocalizedStringKey(title)).font(.system(size: 12, weight: .semibold))
                Text(LocalizedStringKey(message)).font(.system(size: 11)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            .padding(12).frame(width: 260, alignment: .leading)
        }
        .help(LocalizedStringKey("查看说明"))
    }
}
