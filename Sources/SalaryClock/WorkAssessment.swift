import Foundation

/// 当前工作的补充资料。独立于薪资配置保存；V1 字段保留并兼容解码。
struct WorkAssessmentProfile: Codable, Equatable {
    // V1 fields
    var commuteMinutesPerDay: Double = 0
    var annualLeaveDays: Double = 5
    var paidSickLeaveDays: Double = 0
    var workFromHomeDaysPerWeek: Double = 0
    var companyType: WorkCompanyType = .privateCompany
    var stabilityRating: Int = 3
    var managerRating: Int = 3
    var teamRating: Int = 3
    var workplaceRating: Int = 3
    var benefitsRating: Int = 3
    var growthRating: Int = 3
    var autonomyRating: Int = 3

    // V2 personal / market context
    var age: Int = 25
    var education: WorkEducation = .bachelor
    var schoolTier: WorkSchoolTier = .ordinary
    var educationForm: WorkEducationForm = .unspecified
    var totalExperienceYears: Double = 0
    var currentTenureYears: Double = 1
    var roleLevel: WorkRoleLevel = .intermediate
    var industry: String = ""
    var referenceAnnualSalary: Double = 0

    // V2 location / living costs
    var workCity: String = ""
    var cityTier: WorkCityTier = .tierOne
    var isHometown: Bool = false
    var monthlyHousingCost: Double = 0
    /// 用户明确确认过住房支出（允许为 0）；用于区分真实的零支出与未填写。
    var monthlyHousingCostEntered: Bool = false
    var monthlyHousingSubsidy: Double = 0

    // V2 work intensity / benefits
    var weeklyOvertimeHours: Double = 0
    var weeklyStandbyHours: Double = 0
    var shuttleProvided: Bool = false
    var shuttleMonthlySavings: Double = 0
    var shuttleExtraCommuteMinutes: Double = 0
    var cafeteriaProvided: Bool = false
    var mealSavingsPerWorkday: Double = 0
    var contractType: WorkContractType = .standard
    var socialInsuranceCompliant: Int = 3
    var wagePaymentReliability: Int = 3
    var skillTransferability: Int = 3
    /// 用户主动确认过的资料字段；与字段值分离，避免默认值被误判为已填写。
    var confirmedFields: Set<String> = []

    private enum CodingKeys: String, CodingKey, CaseIterable {
        case commuteMinutesPerDay, annualLeaveDays, paidSickLeaveDays, workFromHomeDaysPerWeek
        case companyType, stabilityRating, managerRating, teamRating, workplaceRating, benefitsRating, growthRating, autonomyRating
        case age, education, schoolTier, educationForm, totalExperienceYears, currentTenureYears, roleLevel, industry, referenceAnnualSalary
        case workCity, cityTier, isHometown, monthlyHousingCost, monthlyHousingCostEntered, monthlyHousingSubsidy
        case weeklyOvertimeHours, weeklyStandbyHours, shuttleProvided, shuttleMonthlySavings, shuttleExtraCommuteMinutes
        case cafeteriaProvided, mealSavingsPerWorkday, contractType, socialInsuranceCompliant, wagePaymentReliability, skillTransferability
        case confirmedFields
    }

    init() {}

    init(from decoder: Decoder) throws {
        let v = try decoder.container(keyedBy: CodingKeys.self)
        commuteMinutesPerDay = Self.clamp(try v.decodeIfPresent(Double.self, forKey: .commuteMinutesPerDay) ?? 0, 0...600)
        annualLeaveDays = Self.clamp(try v.decodeIfPresent(Double.self, forKey: .annualLeaveDays) ?? 5, 0...60)
        paidSickLeaveDays = Self.clamp(try v.decodeIfPresent(Double.self, forKey: .paidSickLeaveDays) ?? 0, 0...60)
        workFromHomeDaysPerWeek = Self.clamp(try v.decodeIfPresent(Double.self, forKey: .workFromHomeDaysPerWeek) ?? 0, 0...7)
        companyType = try v.decodeIfPresent(WorkCompanyType.self, forKey: .companyType) ?? .privateCompany
        stabilityRating = Self.rating(try v.decodeIfPresent(Int.self, forKey: .stabilityRating) ?? 3)
        managerRating = Self.rating(try v.decodeIfPresent(Int.self, forKey: .managerRating) ?? 3)
        teamRating = Self.rating(try v.decodeIfPresent(Int.self, forKey: .teamRating) ?? 3)
        workplaceRating = Self.rating(try v.decodeIfPresent(Int.self, forKey: .workplaceRating) ?? 3)
        benefitsRating = Self.rating(try v.decodeIfPresent(Int.self, forKey: .benefitsRating) ?? 3)
        growthRating = Self.rating(try v.decodeIfPresent(Int.self, forKey: .growthRating) ?? 3)
        autonomyRating = Self.rating(try v.decodeIfPresent(Int.self, forKey: .autonomyRating) ?? 3)
        age = min(80, max(16, try v.decodeIfPresent(Int.self, forKey: .age) ?? 25))
        education = try v.decodeIfPresent(WorkEducation.self, forKey: .education) ?? .bachelor
        schoolTier = try v.decodeIfPresent(WorkSchoolTier.self, forKey: .schoolTier) ?? .ordinary
        educationForm = try v.decodeIfPresent(WorkEducationForm.self, forKey: .educationForm) ?? .unspecified
        totalExperienceYears = Self.clamp(try v.decodeIfPresent(Double.self, forKey: .totalExperienceYears) ?? 0, 0...60)
        currentTenureYears = Self.clamp(try v.decodeIfPresent(Double.self, forKey: .currentTenureYears) ?? 1, 0...60)
        roleLevel = try v.decodeIfPresent(WorkRoleLevel.self, forKey: .roleLevel) ?? .intermediate
        industry = String((try v.decodeIfPresent(String.self, forKey: .industry) ?? "").prefix(80))
        referenceAnnualSalary = Self.clamp(try v.decodeIfPresent(Double.self, forKey: .referenceAnnualSalary) ?? 0, 0...10_000_000)
        workCity = String((try v.decodeIfPresent(String.self, forKey: .workCity) ?? "").prefix(80))
        cityTier = try v.decodeIfPresent(WorkCityTier.self, forKey: .cityTier) ?? .tierOne
        isHometown = try v.decodeIfPresent(Bool.self, forKey: .isHometown) ?? false
        monthlyHousingCost = Self.clamp(try v.decodeIfPresent(Double.self, forKey: .monthlyHousingCost) ?? 0, 0...200_000)
        monthlyHousingCostEntered = try v.decodeIfPresent(Bool.self, forKey: .monthlyHousingCostEntered) ?? (monthlyHousingCost > 0)
        monthlyHousingSubsidy = Self.clamp(try v.decodeIfPresent(Double.self, forKey: .monthlyHousingSubsidy) ?? 0, 0...100_000)
        weeklyOvertimeHours = Self.clamp(try v.decodeIfPresent(Double.self, forKey: .weeklyOvertimeHours) ?? 0, 0...100)
        weeklyStandbyHours = Self.clamp(try v.decodeIfPresent(Double.self, forKey: .weeklyStandbyHours) ?? 0, 0...100)
        shuttleProvided = try v.decodeIfPresent(Bool.self, forKey: .shuttleProvided) ?? false
        shuttleMonthlySavings = Self.clamp(try v.decodeIfPresent(Double.self, forKey: .shuttleMonthlySavings) ?? 0, 0...20_000)
        shuttleExtraCommuteMinutes = Self.clamp(try v.decodeIfPresent(Double.self, forKey: .shuttleExtraCommuteMinutes) ?? 0, 0...300)
        cafeteriaProvided = try v.decodeIfPresent(Bool.self, forKey: .cafeteriaProvided) ?? false
        mealSavingsPerWorkday = Self.clamp(try v.decodeIfPresent(Double.self, forKey: .mealSavingsPerWorkday) ?? 0, 0...500)
        contractType = try v.decodeIfPresent(WorkContractType.self, forKey: .contractType) ?? .standard
        socialInsuranceCompliant = Self.rating(try v.decodeIfPresent(Int.self, forKey: .socialInsuranceCompliant) ?? 3)
        wagePaymentReliability = Self.rating(try v.decodeIfPresent(Int.self, forKey: .wagePaymentReliability) ?? 3)
        skillTransferability = Self.rating(try v.decodeIfPresent(Int.self, forKey: .skillTransferability) ?? 3)
        confirmedFields = try v.decodeIfPresent(Set<String>.self, forKey: .confirmedFields) ?? Self.inferConfirmedFields(from: self)
    }

    private static func inferConfirmedFields(from p: WorkAssessmentProfile) -> Set<String> {
        var fields = Set<String>()
        if p.age != 25 { fields.insert("age") }
        if p.education != .bachelor { fields.insert("education") }
        if p.schoolTier != .ordinary { fields.insert("schoolTier") }
        if p.educationForm != .unspecified { fields.insert("educationForm") }
        if p.totalExperienceYears > 0 { fields.insert("totalExperienceYears") }
        if p.currentTenureYears != 1 { fields.insert("currentTenureYears") }
        if p.roleLevel != .intermediate { fields.insert("roleLevel") }
        if !p.industry.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { fields.insert("industry") }
        if !p.workCity.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { fields.insert("workCity") }
        if p.cityTier != .tierOne { fields.insert("cityTier") }
        if p.isHometown { fields.insert("isHometown") }
        if p.monthlyHousingCostEntered { fields.insert("monthlyHousingCost") }
        if p.monthlyHousingSubsidy > 0 { fields.insert("monthlyHousingSubsidy") }
        if p.commuteMinutesPerDay > 0 { fields.insert("commuteMinutesPerDay") }
        if p.annualLeaveDays != 5 { fields.insert("annualLeaveDays") }
        if p.paidSickLeaveDays > 0 { fields.insert("paidSickLeaveDays") }
        if p.workFromHomeDaysPerWeek > 0 { fields.insert("workFromHomeDaysPerWeek") }
        if p.weeklyOvertimeHours > 0 { fields.insert("weeklyOvertimeHours") }
        if p.weeklyStandbyHours > 0 { fields.insert("weeklyStandbyHours") }
        if p.shuttleProvided { fields.formUnion(["shuttleProvided", "shuttleMonthlySavings", "shuttleExtraCommuteMinutes"]) }
        if p.cafeteriaProvided { fields.formUnion(["cafeteriaProvided", "mealSavingsPerWorkday"]) }
        if p.companyType != .privateCompany { fields.insert("companyType") }
        if p.contractType != .standard { fields.insert("contractType") }
        for (key, value) in [("stabilityRating", p.stabilityRating), ("managerRating", p.managerRating), ("teamRating", p.teamRating), ("workplaceRating", p.workplaceRating), ("benefitsRating", p.benefitsRating), ("growthRating", p.growthRating), ("autonomyRating", p.autonomyRating), ("socialInsuranceCompliant", p.socialInsuranceCompliant), ("wagePaymentReliability", p.wagePaymentReliability), ("skillTransferability", p.skillTransferability)] where value != 3 { fields.insert(key) }
        return fields
    }

    private static func clamp(_ value: Double, _ range: ClosedRange<Double>) -> Double { min(range.upperBound, max(range.lowerBound, value.isFinite ? value : range.lowerBound)) }
    private static func rating(_ value: Int) -> Int { min(5, max(1, value)) }
}

enum WorkCompanyType: String, Codable, CaseIterable, Identifiable {
    case government = "政府 / 事业单位"
    case stateOwned = "国企 / 大型企业"
    case foreignCompany = "外企 / 规范化企业"
    case privateCompany = "民营企业"
    case dispatch = "劳务派遣 / 外包"
    case freelance = "自由职业"
    var id: String { rawValue }
}

enum WorkEducation: String, Codable, CaseIterable, Identifiable {
    case belowCollege = "高中 / 中专及以下"
    case college = "大专"
    case bachelor = "本科"
    case master = "硕士"
    case doctorate = "博士"
    var id: String { rawValue }
}

enum WorkSchoolTier: String, Codable, CaseIterable, Identifiable {
    case vocational = "职业院校"
    case ordinary = "普通院校 / 双非"
    case key = "重点院校 / 211"
    case top = "顶尖院校 / 985"
    var id: String { rawValue }
}

enum WorkEducationForm: String, Codable, CaseIterable, Identifiable {
    case unspecified = "未填写 / 不详"
    case fullTime = "全日制普通高等教育"
    case partTimeGraduate = "非全日制研究生"
    case adultEducation = "非全日制成人高等教育（成考/函授/业余）"
    case openUniversity = "国家开放大学 / 开放教育"
    case selfStudy = "高等教育自学考试"
    case onlineEducation = "网络教育（历史学历）"
    case other = "其他形式"
    var id: String { rawValue }
}

enum WorkRoleLevel: String, Codable, CaseIterable, Identifiable {
    case entry = "初级 / 助理"
    case intermediate = "中级 / 独立负责"
    case senior = "高级 / 专家"
    case lead = "主管 / 管理者"
    var id: String { rawValue }
}

enum WorkCityTier: String, Codable, CaseIterable, Identifiable {
    case tierOne = "一线城市"
    case newTierOne = "新一线城市"
    case tierTwo = "二线城市"
    case tierThree = "三线及以下"
    var id: String { rawValue }
    var costFactor: Double {
        switch self { case .tierOne: return 1.00; case .newTierOne: return 0.82; case .tierTwo: return 0.68; case .tierThree: return 0.55 }
    }
}

enum WorkContractType: String, Codable, CaseIterable, Identifiable {
    case standard = "标准劳动合同"
    case fixedTerm = "固定期限合同"
    case dispatch = "劳务派遣 / 外包合同"
    case freelance = "无固定雇佣关系 / 自由职业"
    var id: String { rawValue }
}

struct WorkAssessmentDimension: Identifiable, Equatable {
    let id: String
    let title: String
    let score: Double
    let weight: Double
}

struct WorkAssessmentCompletenessGroup: Identifiable, Equatable {
    let id: String
    let title: String
    let weight: Double
    let completedCount: Int
    let totalCount: Int
    let missingItems: [String]
    var percentage: Double { totalCount == 0 ? 100 : Double(completedCount) / Double(totalCount) * 100 }
}

struct WorkAssessmentScore: Equatable {
    let total: Double
    let dimensions: [WorkAssessmentDimension]
    let effectiveHourlyValue: Double
    let annualWorkdays: Double
    let dailyWorkHours: Double
    let dailyCommuteHours: Double
    let annualNetEconomicValue: Double
    let annualCommittedHours: Double
    let annualBenefitSavings: Double
    let annualHousingCost: Double
    let dataCompleteness: Double
    let completenessGroups: [WorkAssessmentCompletenessGroup]
    let suggestions: [String]

    var grade: String {
        switch total { case 85...: return "很不错"; case 70..<85: return "值得肯定"; case 55..<70: return "中规中矩"; case 40..<55: return "有明显短板"; default: return "需要认真审视" }
    }
    var summary: String {
        switch total { case 85...: return "综合回报、时间成本、发展和保障表现较好。"; case 70..<85: return "整体条件不错，仍有可量化的改善空间。"; case 55..<70: return "整体处于中间水平，建议重点审视低分维度。"; case 40..<55: return "工作回报或工作体验存在较明显短板。"; default: return "当前工作可能存在多项结构性问题，建议准备改善或备选方案。" }
    }
}

enum WorkAssessmentCalculator {
    static let weights: [(String, Double)] = [("薪酬回报", 0.25), ("工作生活", 0.20), ("职业发展", 0.15), ("福利环境", 0.15), ("稳定保障", 0.15), ("地域适配", 0.10)]

    static func evaluate(profile p: WorkAssessmentProfile, settings: SalarySettings, now: Date = Date(), calendar: Calendar = .current) -> WorkAssessmentScore {
        let scheduledDays = Double(settings.workdays.count)
        let start = Double(settings.startHour * 60 + settings.startMinute)
        let end = Double(settings.endHour * 60 + settings.endMinute)
        let lunch = settings.lunchBreakEnabled ? max(0, Double(settings.lunchEndHour * 60 + settings.lunchEndMinute - settings.lunchStartHour * 60 - settings.lunchStartMinute)) : 0
        let dailyWorkHours = max(0, end - start - lunch) / 60
        let wfhDays = min(scheduledDays, max(0, p.workFromHomeDaysPerWeek))
        let officeRatio = scheduledDays > 0 ? (scheduledDays - wfhDays) / scheduledDays : 0
        let commuteMinutes = p.commuteMinutesPerDay + (p.shuttleProvided ? p.shuttleExtraCommuteMinutes : 0)
        let commuteHours = min(600, max(0, commuteMinutes)) / 60

        let year = calendar.component(.year, from: now)
        let yearStart = calendar.date(from: DateComponents(year: year, month: 1, day: 1)) ?? now
        let nextYear = calendar.date(from: DateComponents(year: year + 1, month: 1, day: 1)) ?? now
        var cursor = yearStart
        var calendarWorkdays = 0.0
        while cursor < nextYear {
            if ChinaWorkCalendar.classification(for: cursor, settings: settings, calendar: calendar).isWorkday { calendarWorkdays += 1 }
            guard let next = calendar.date(byAdding: .day, value: 1, to: cursor), next > cursor else { break }
            cursor = next
        }
        let annualWorkdays = max(1, calendarWorkdays - min(60, max(0, p.annualLeaveDays)) - min(60, max(0, p.paidSickLeaveDays)))
        let annualCommuteHours = annualWorkdays * commuteHours * officeRatio
        let annualOvertimeHours = p.weeklyOvertimeHours * 52
        let annualStandbyHours = p.weeklyStandbyHours * 52
        let annualScheduledHours = annualWorkdays * dailyWorkHours
        let annualCommittedHours = max(1, annualScheduledHours + annualCommuteHours + annualOvertimeHours + annualStandbyHours)
        let baseAnnualIncome = max(0, SalaryCalculator.snapshot(settings: settings, now: now, calendar: calendar).annualSalary)
        let annualBenefits = (p.shuttleProvided ? p.shuttleMonthlySavings * 12 : 0)
            + (p.cafeteriaProvided ? p.mealSavingsPerWorkday * annualWorkdays : 0)
            + p.monthlyHousingSubsidy * 12
        let annualHousingCost = p.monthlyHousingCost * 12
        let netEconomicValue = max(0, baseAnnualIncome + annualBenefits - annualHousingCost)
        let hourlyValue = netEconomicValue / annualCommittedHours

        // 有用户提供的同城/同岗位参考年薪时优先比较；未提供时采用透明的绝对时薪分档，不伪造市场薪资数据。
        let compensation: Double
        if p.referenceAnnualSalary > 0 {
            let ratio = (baseAnnualIncome + annualBenefits) / p.referenceAnnualSalary
            compensation = clamp(70 + 30 * log2(max(0.25, min(2.0, ratio))), 0, 100)
        } else {
            compensation = piecewise(hourlyValue, [(0, 10), (15, 25), (25, 40), (35, 55), (50, 70), (70, 85), (100, 100)])
        }

        let avgDailyCommitment = dailyWorkHours + commuteHours * officeRatio + (p.weeklyOvertimeHours + p.weeklyStandbyHours) / max(1, scheduledDays)
        let dailyScore = piecewise(avgDailyCommitment, [(7, 100), (8, 92), (9, 78), (10, 62), (11, 45), (12, 25), (14, 10)])
        let weeklyScore = piecewise(scheduledDays, [(4, 100), (5, 88), (6, 55), (7, 20)])
        let leaveScore = clamp(45 + min(30, p.annualLeaveDays) * 1.8 + min(10, p.paidSickLeaveDays) * 0.5, 0, 100)
        let remoteScore = scheduledDays > 0 ? 60 + (wfhDays / scheduledDays) * 40 : 60
        let workLife = dailyScore * 0.38 + weeklyScore * 0.18 + leaveScore * 0.18 + remoteScore * 0.10 + (100 - min(100, (p.weeklyOvertimeHours + p.weeklyStandbyHours) * 3)) * 0.10 + (p.shuttleProvided ? 2 : 0) - min(2, p.shuttleExtraCommuteMinutes / 60)

        // Every editable profile field contributes to at least one dimension. Contextual factors use deliberately small, bounded adjustments.
        let educationPoints: Double
        switch p.education { case .belowCollege: educationPoints = 0; case .college: educationPoints = 4; case .bachelor: educationPoints = 8; case .master: educationPoints = 12; case .doctorate: educationPoints = 14 }
        let schoolPoints: Double
        switch p.schoolTier { case .vocational: schoolPoints = 0; case .ordinary: schoolPoints = 2; case .key: schoolPoints = 5; case .top: schoolPoints = 7 }
        let educationFormPoints: Double
        switch p.educationForm { case .unspecified: educationFormPoints = 0; case .fullTime: educationFormPoints = 3; case .partTimeGraduate: educationFormPoints = 2; case .adultEducation: educationFormPoints = 1; case .openUniversity: educationFormPoints = 1; case .selfStudy: educationFormPoints = 2; case .onlineEducation: educationFormPoints = 1; case .other: educationFormPoints = 0.5 }
        let rolePoints: Double
        switch p.roleLevel { case .entry: rolePoints = 0; case .intermediate: rolePoints = 3; case .senior: rolePoints = 6; case .lead: rolePoints = 8 }
        let experiencePoints = min(8, max(0, p.totalExperienceYears) * 0.8)
        let tenurePoints = min(4, max(0, p.currentTenureYears) * 0.5)
        let agePoints = 3 - min(3, abs(Double(p.age) - 32) * 0.12)
        let educationFormAdjustment = educationFormPoints
        let industryText = p.industry.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let industryPoints: Double
        if industryText.isEmpty { industryPoints = 0 }
        else if ["软件", "互联网", "人工智能", "ai", "芯片", "医药", "医疗", "新能源", "半导体"].contains(where: { industryText.contains($0) }) { industryPoints = 6 }
        else if ["教育", "金融", "制造", "通信", "自动化", "数据"].contains(where: { industryText.contains($0) }) { industryPoints = 4 }
        else { industryPoints = 2 }
        let career = clamp(Double(p.growthRating) * 7 + Double(p.autonomyRating) * 5 + Double(p.skillTransferability) * 4 + educationPoints * 0.55 + schoolPoints * 0.35 + educationFormAdjustment * 0.25 + rolePoints + experiencePoints + tenurePoints + agePoints + industryPoints, 0, 100)
        let workplace = Double(p.managerRating + p.teamRating + p.workplaceRating + p.benefitsRating) * 5
        let benefitScore = clamp(workplace * 0.60 + (p.cafeteriaProvided ? 8 : 0) + (p.shuttleProvided ? 8 : 0) + (p.cafeteriaProvided ? min(8, p.mealSavingsPerWorkday / 10) : 0) + (p.shuttleProvided ? min(8, p.shuttleMonthlySavings / 250) : 0), 0, 100)
        let contractPenalty: Double
        switch p.contractType { case .standard: contractPenalty = 0; case .fixedTerm: contractPenalty = 6; case .dispatch: contractPenalty = 18; case .freelance: contractPenalty = 22 }
        let companyAdjustment: Double
        switch p.companyType { case .government: companyAdjustment = 8; case .stateOwned: companyAdjustment = 6; case .foreignCompany: companyAdjustment = 5; case .privateCompany: companyAdjustment = 2; case .dispatch: companyAdjustment = -5; case .freelance: companyAdjustment = -4 }
        let stability = clamp(Double(p.stabilityRating) * 10 + Double(p.socialInsuranceCompliant) * 4 + Double(p.wagePaymentReliability) * 4 - contractPenalty + companyAdjustment, 0, 100)
        let housingBurden = baseAnnualIncome > 0 ? min(1, annualHousingCost / baseAnnualIncome) : 1
        let cityName = p.workCity.trimmingCharacters(in: .whitespacesAndNewlines)
        let cityNameAdjustment: Double = cityName.isEmpty ? 0 : ( ["上海", "北京", "深圳", "广州"].contains(where: { cityName.contains($0) }) ? 3 : 1 )
        let cityCostAdjustment = p.cityTier.costFactor
        let location = clamp(52 + (p.isHometown ? 10 : 0) + (0.68 - cityCostAdjustment) * 22 - housingBurden * 30 + min(8, p.monthlyHousingSubsidy / 500) + cityNameAdjustment, 0, 100)

        let values = [compensation, workLife, career, benefitScore, stability, location]
        let total = zip(values, weights).reduce(0.0) { $0 + $1.0 * $1.1.1 }
        var suggestions: [String] = []
        if avgDailyCommitment >= 10 { suggestions.append("工作、通勤及待命合计占用时间偏长，优先评估缩短通勤或明确加班边界。") }
        if p.weeklyOvertimeHours >= 8 || p.weeklyStandbyHours >= 5 { suggestions.append("每周加班或待命时间较多，建议记录实际工时并确认补偿安排。") }
        if p.monthlyHousingCost > 0 && housingBurden > 0.30 { suggestions.append("住房成本占年收入比例较高，可比较住房补贴、通勤距离和居住方案。") }
        if p.stabilityRating <= 2 || p.socialInsuranceCompliant <= 2 || p.wagePaymentReliability <= 2 { suggestions.append("稳定或劳动保障评价偏低，建议核对劳动合同、工资流水、社保和公积金缴纳记录。") }
        if p.growthRating <= 2 || p.skillTransferability <= 2 { suggestions.append("成长或技能可迁移性偏低，建议优先积累可展示的项目成果和跨公司通用技能。") }
        if p.referenceAnnualSalary <= 0 { suggestions.append("尚未填写同城市、同岗位、相近经验的参考年薪；薪酬维度暂按绝对折算时薪估算。") }
        if suggestions.isEmpty { suggestions.append("暂未发现突出的结构性短板，建议每 3–6 个月更新一次工作条件和市场参考薪资。") }

        let completenessGroups = makeCompletenessGroups(profile: p, settings: settings)
        let completeness = completenessGroups.reduce(0.0) { $0 + $1.percentage * $1.weight }
        return WorkAssessmentScore(total: clamp(total, 0, 100), dimensions: zip(values, weights).enumerated().map { index, pair in
            WorkAssessmentDimension(id: "d\(index)", title: pair.1.0, score: clamp(pair.0, 0, 100), weight: pair.1.1)
        }, effectiveHourlyValue: hourlyValue, annualWorkdays: annualWorkdays, dailyWorkHours: dailyWorkHours,
           dailyCommuteHours: commuteHours, annualNetEconomicValue: netEconomicValue, annualCommittedHours: annualCommittedHours,
           annualBenefitSavings: annualBenefits, annualHousingCost: annualHousingCost, dataCompleteness: completeness,
           completenessGroups: completenessGroups, suggestions: suggestions)
    }

    private static func makeCompletenessGroups(profile p: WorkAssessmentProfile, settings: SalarySettings) -> [WorkAssessmentCompletenessGroup] {
        func group(_ id: String, _ title: String, _ weight: Double, _ fields: [(String, String, Bool)]) -> WorkAssessmentCompletenessGroup {
            let missing = fields.filter { !$0.2 }.map { $0.1 }
            return WorkAssessmentCompletenessGroup(id: id, title: title, weight: weight,
                                                   completedCount: fields.count - missing.count,
                                                   totalCount: fields.count, missingItems: missing)
        }
        func hasText(_ value: String) -> Bool { !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        // Numeric zero, false toggles and valid enum defaults are real values, not empty fields.
        // Market reference salary is optional and intentionally excluded from completeness.
        return [
            group("personal", "个人背景与职业信息", 0.20, [
                ("age", "年龄", (16...80).contains(p.age)), ("education", "最高学历", true),
                ("schoolTier", "院校层次", true), ("educationForm", "学习形式", p.educationForm != .unspecified),
                ("totalExperienceYears", "工作年限", p.totalExperienceYears.isFinite && (0...60).contains(p.totalExperienceYears)),
                ("currentTenureYears", "本公司年限", p.currentTenureYears.isFinite && (0...60).contains(p.currentTenureYears)),
                ("roleLevel", "岗位级别", true), ("industry", "行业", hasText(p.industry))
            ]),
            group("salary", "薪酬信息", 0.20, [
                ("salary", "薪资设置中的月薪", settings.monthlySalary > 0)
            ]),
            group("location", "城市与居住成本", 0.15, [
                ("workCity", "工作城市", hasText(p.workCity)), ("cityTier", "城市层级", true),
                ("isHometown", "是否家乡就业", true),
                ("monthlyHousingCost", "月住房支出", p.monthlyHousingCost.isFinite && (0...200_000).contains(p.monthlyHousingCost)),
                ("monthlyHousingSubsidy", "月住房补贴", p.monthlyHousingSubsidy.isFinite && (0...100_000).contains(p.monthlyHousingSubsidy))
            ]),
            group("schedule", "工作时间与通勤", 0.20, [
                ("commuteMinutesPerDay", "每日往返通勤", p.commuteMinutesPerDay.isFinite && (0...600).contains(p.commuteMinutesPerDay)),
                ("annualLeaveDays", "带薪年假", p.annualLeaveDays.isFinite && (0...60).contains(p.annualLeaveDays)),
                ("paidSickLeaveDays", "带薪病假", p.paidSickLeaveDays.isFinite && (0...60).contains(p.paidSickLeaveDays)),
                ("workFromHomeDaysPerWeek", "每周居家办公", p.workFromHomeDaysPerWeek.isFinite && (0...7).contains(p.workFromHomeDaysPerWeek)),
                ("weeklyOvertimeHours", "每周加班", p.weeklyOvertimeHours.isFinite && (0...100).contains(p.weeklyOvertimeHours)),
                ("weeklyStandbyHours", "每周待命", p.weeklyStandbyHours.isFinite && (0...100).contains(p.weeklyStandbyHours))
            ]),
            group("benefits", "公司福利", 0.10, [
                ("shuttleProvided", "是否提供班车", true),
                ("shuttleMonthlySavings", "班车每月节省金额", !p.shuttleProvided || (p.shuttleMonthlySavings.isFinite && (0...20_000).contains(p.shuttleMonthlySavings))),
                ("shuttleExtraCommuteMinutes", "班车额外通勤时间", !p.shuttleProvided || (p.shuttleExtraCommuteMinutes.isFinite && (0...300).contains(p.shuttleExtraCommuteMinutes))),
                ("cafeteriaProvided", "是否提供食堂", true),
                ("mealSavingsPerWorkday", "食堂每工作日节省金额", !p.cafeteriaProvided || (p.mealSavingsPerWorkday.isFinite && (0...500).contains(p.mealSavingsPerWorkday)))
            ]),
            group("employment", "劳动保障与工作体验", 0.15, [
                ("companyType", "公司类型", true), ("contractType", "合同类型", true),
                ("stabilityRating", "岗位稳定性评价", (1...5).contains(p.stabilityRating)),
                ("socialInsuranceCompliant", "社保公积金合规评价", (1...5).contains(p.socialInsuranceCompliant)),
                ("wagePaymentReliability", "工资发放评价", (1...5).contains(p.wagePaymentReliability)),
                ("managerRating", "管理方式评价", (1...5).contains(p.managerRating)),
                ("teamRating", "团队氛围评价", (1...5).contains(p.teamRating)),
                ("workplaceRating", "办公环境评价", (1...5).contains(p.workplaceRating)),
                ("benefitsRating", "福利体验评价", (1...5).contains(p.benefitsRating)),
                ("growthRating", "职业成长评价", (1...5).contains(p.growthRating)),
                ("autonomyRating", "工作自主性评价", (1...5).contains(p.autonomyRating)),
                ("skillTransferability", "技能可迁移性评价", (1...5).contains(p.skillTransferability))
            ])
        ]
    }

    private static func clamp(_ value: Double, _ lower: Double, _ upper: Double) -> Double { min(upper, max(lower, value.isFinite ? value : lower)) }
    private static func piecewise(_ value: Double, _ points: [(Double, Double)]) -> Double {
        guard let first = points.first, let last = points.last else { return 0 }
        if value <= first.0 { return first.1 }
        if value >= last.0 { return last.1 }
        for index in 1..<points.count where value <= points[index].0 {
            let a = points[index - 1], b = points[index]
            let ratio = (value - a.0) / (b.0 - a.0)
            return a.1 + (b.1 - a.1) * ratio
        }
        return last.1
    }
}
