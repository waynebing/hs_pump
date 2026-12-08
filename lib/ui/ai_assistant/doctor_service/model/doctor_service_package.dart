class DoctorServicePackage {
  const DoctorServicePackage({
    required this.name,
    required this.managementCycle,
    required this.audience,
    required this.goal,
    required this.services,
    required this.priceYuan,
  });

  final String name;
  final String managementCycle;
  final String audience;
  final String goal;
  final List<String> services;
  final int priceYuan;
}

const List<DoctorServicePackage> doctorServicePackages = [
  DoctorServicePackage(
    name: '糖尿病基础服务包',
    managementCycle: '1个月',
    audience: '院外控糖不熟练、依从性差的患者，血糖波动大患者，以及刚调整用药或胰岛素方案的患者。',
    goal: '快速摸清全天血糖波动规律，纠正不良生活方式，优化初始用药方案，建立基础自我管理能力。',
    services: [
      '14天动态血糖监测及CGM血糖分析报告',
      '30天用药、饮食、运动咨询',
      '“医生+专业化AI”每天24小时全方位服务',
      '包含1个CGM血糖探头',
    ],
    priceYuan: 300,
  ),
  DoctorServicePackage(
    name: '控糖服务包',
    managementCycle: '6个月',
    audience: '反复出现阶段性血糖波动或异常的患者。',
    goal: '持续校准血糖治疗和干预方案，固化健康生活习惯，提升血糖达标率，预防早期并发症。',
    services: [
      '6个月动态血糖监测及4个CGM血糖专业分析报告',
      '180天用药、饮食、运动咨询',
      '“医生+专业化AI”每天24小时全方位服务',
      '包含4个CGM血糖探头',
    ],
    priceYuan: 1500,
  ),
  DoctorServicePackage(
    name: '稳糖服务包',
    managementCycle: '12个月',
    audience: '血糖反复不达标、病程较长，合并高血压、高血脂、肾病前期或并发症风险较高的糖尿病患者。',
    goal: '实现全年血糖持续达标，预防糖尿病肾病、视网膜病变、周围神经病变等远期并发症，降低再入院率。',
    services: [
      '12个月动态血糖监测及6个CGM血糖专业分析报告',
      '360天用药、饮食、运动咨询',
      '“医生+专业化AI”每天24小时全方位服务',
      '包含6个CGM血糖探头',
    ],
    priceYuan: 2800,
  ),
  DoctorServicePackage(
    name: '妊娠血糖服务包',
    managementCycle: '孕初期至产后1个月',
    audience: '妊娠期糖尿病、糖耐量异常、孕期血糖偏高或血糖不稳定的孕产妇。',
    goal: '实现妊娠期血糖达标，保持血糖稳定。',
    services: [
      '10个月动态血糖监测及10个CGM血糖专业分析报告',
      '针对孕早中期、待产期和产后恢复期制定不同血糖控制方案',
      '“医生+专业化AI”每天24小时全方位服务',
      '包含10个CGM血糖探头',
    ],
    priceYuan: 3600,
  ),
];
