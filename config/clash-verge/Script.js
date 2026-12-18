function main(config) {
  const GROUPS = {
    MAIN: "My 🌎 常用地区",
    HK: "My 🇭🇰 香港地区",
    SG: "My 🇸🇬 新加坡地区",
    JP: "My 🇯🇵 日本地区",
    US: "My 🇺🇸 美国地区",
    AU: "My 🇦🇺 澳洲地区",
    AUTO_HK: "⚡ 🇭🇰 香港自动测速",
    AUTO_SG: "⚡ 🇸🇬 新加坡自动测速",
    AUTO_JP: "⚡ 🇯🇵 日本自动测速",
    AUTO_US: "⚡ 🇺🇸 美国自动测速",
    AUTO_AU: "⚡ 🇦🇺 澳洲自动测速",
  };

  const excludeKeywords = ["美国02|流媒体 0.1倍", "测试", "过期"];
  const proxies = Array.isArray(config.proxies) ? config.proxies : [];

  // 1. 正则筛选
  const hkReg = /香港|HK|Hong Kong/i;
  const sgReg = /新加坡|SG|Singapore/i;
  const jpReg = /日本|JP|Japan/i;
  const usReg = /美国|US|United States|America/i;
  const auReg = /澳洲|AU|Australia/i;

  const isNotExcluded = (p) =>
    p && typeof p.name === "string" && !excludeKeywords.some((k) => p.name.includes(k));

  const hkNodes = proxies.filter((p) => hkReg.test(p.name) && isNotExcluded(p)).map((p) => p.name);
  const sgNodes = proxies.filter((p) => sgReg.test(p.name) && isNotExcluded(p)).map((p) => p.name);
  const jpNodes = proxies.filter((p) => jpReg.test(p.name) && isNotExcluded(p)).map((p) => p.name);
  const usNodes = proxies.filter((p) => usReg.test(p.name) && isNotExcluded(p)).map((p) => p.name);
  const auNodes = proxies.filter((p) => auReg.test(p.name) && isNotExcluded(p)).map((p) => p.name);

  // --- 辅助函数：自动测速组 ---
  const createAutoGroup = (name, nodes) => ({
    name: name,
    type: "url-test",
    proxies: nodes.length > 0 ? nodes : ["DIRECT"],
    url: "http://www.gstatic.com/generate_204",
    interval: 300,
    tolerance: 50,
  });

  // 2. 策略组配置
  const autoHK = createAutoGroup(GROUPS.AUTO_HK, hkNodes);
  const autoSG = createAutoGroup(GROUPS.AUTO_SG, sgNodes);
  const autoJP = createAutoGroup(GROUPS.AUTO_JP, jpNodes);
  const autoUS = createAutoGroup(GROUPS.AUTO_US, usNodes);
  const autoAU = createAutoGroup(GROUPS.AUTO_AU, auNodes);

  const groupHK = { name: GROUPS.HK, type: "select", proxies: [GROUPS.AUTO_HK, ...hkNodes] };
  const groupSG = { name: GROUPS.SG, type: "select", proxies: [GROUPS.AUTO_SG, ...sgNodes] };
  const groupJP = { name: GROUPS.JP, type: "select", proxies: [GROUPS.AUTO_JP, ...jpNodes] };
  const groupUS = { name: GROUPS.US, type: "select", proxies: [GROUPS.AUTO_US, ...usNodes] };
  const groupAU = { name: GROUPS.AU, type: "select", proxies: [GROUPS.AUTO_AU, ...auNodes] };

  const myGroup = {
    name: GROUPS.MAIN,
    type: "select",
    proxies: [GROUPS.HK, GROUPS.US, GROUPS.SG, GROUPS.JP, GROUPS.AU, "DIRECT"],
  };

  config["proxy-groups"] = [
    myGroup,
    groupUS,
    groupHK,
    groupSG,
    groupJP,
    groupAU,
    autoUS,
    autoHK,
    autoSG,
    autoJP,
    autoAU,
    ...(config["proxy-groups"] || []),
  ];

  // 3. 分流规则：保留 Merge.yaml 传入的纯 DIRECT/REJECT 前置规则，再拼接依赖策略组的规则与兜底规则
  const baseRules = Array.isArray(config.rules) ? config.rules : [];
  const proxyRules = [
    // X (Twitter) 走美国地区（按需取消注释）
    // `DOMAIN-SUFFIX,x.com,${GROUPS.US}`,
    // `DOMAIN-SUFFIX,twitter.com,${GROUPS.US}`,

    // 美区 Apple 账号、登录验证、商店购买与充值走美国地区（需排在 GEOSITE,apple-cn 之前）
    `DOMAIN-SUFFIX,appleid.apple.com,${GROUPS.US}`,
    `DOMAIN-SUFFIX,idmsa.apple.com,${GROUPS.US}`,
    `DOMAIN-SUFFIX,buy.itunes.apple.com,${GROUPS.US}`,
    `DOMAIN-SUFFIX,finance-app.itunes.apple.com,${GROUPS.US}`,
    `DOMAIN-SUFFIX,store.apple.com,${GROUPS.US}`,

    // ChatGPT / OpenAI 相关服务走日本地区
    `DOMAIN-SUFFIX,openai.com,${GROUPS.JP}`,
    `DOMAIN-SUFFIX,chatgpt.com,${GROUPS.JP}`,
    `DOMAIN-SUFFIX,oaistatic.com,${GROUPS.JP}`,
    `DOMAIN-SUFFIX,oaiusercontent.com,${GROUPS.JP}`,
    `DOMAIN-SUFFIX,sora.com,${GROUPS.JP}`,

    // Claude / Anthropic 走美国地区
    `DOMAIN-SUFFIX,anthropic.com,${GROUPS.US}`,
    `DOMAIN-SUFFIX,claude.ai,${GROUPS.US}`,

    // Google / Google AI 相关服务走香港地区
    `DOMAIN-SUFFIX,google.com,${GROUPS.HK}`,
    `DOMAIN-SUFFIX,googleapis.com,${GROUPS.HK}`,
    `DOMAIN-SUFFIX,googleusercontent.com,${GROUPS.HK}`,
    `DOMAIN-SUFFIX,gstatic.com,${GROUPS.HK}`,
    `DOMAIN-SUFFIX,google,${GROUPS.HK}`,
    `DOMAIN-SUFFIX,google.dev,${GROUPS.HK}`,
    `DOMAIN-SUFFIX,withgoogle.com,${GROUPS.HK}`,
    `DOMAIN-SUFFIX,deepmind.com,${GROUPS.HK}`,
    `DOMAIN-SUFFIX,firebase.studio,${GROUPS.HK}`,
    `DOMAIN-KEYWORD,generativelanguage,${GROUPS.HK}`,
    `DOMAIN-KEYWORD,recaptcha,${GROUPS.HK}`,
  ];

  config.rules = [
    "DOMAIN,local.adguard.org,DIRECT",
    ...baseRules,
    ...proxyRules,
    "GEOSITE,apple-cn,DIRECT",
    "GEOSITE,CN,DIRECT",
    "GEOIP,CN,DIRECT,no-resolve",
    "GEOIP,LAN,DIRECT,no-resolve",
    `MATCH,${GROUPS.MAIN}`,
  ];

  // 放行 AdGuard 本地内容脚本接口，避免被 Clash Fake-IP 劫持
  config.dns = config.dns || {};
  const fakeIpFilter = Array.isArray(config.dns["fake-ip-filter"])
    ? config.dns["fake-ip-filter"]
    : [];
  if (!fakeIpFilter.includes("local.adguard.org")) {
    fakeIpFilter.push("local.adguard.org");
  }
  config.dns["fake-ip-filter"] = fakeIpFilter;

  return config;
}
