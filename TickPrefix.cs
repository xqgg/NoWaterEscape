using HarmonyLib;
using TaleWorlds.CampaignSystem;
using TaleWorlds.CampaignSystem.CampaignBehaviors;
using TaleWorlds.CampaignSystem.Party;

namespace NoWaterEscape
{
    // 1. 拦截领主日常越狱
    [HarmonyPatch(typeof(PrisonerReleaseCampaignBehavior), "DailyHeroTick")]
    public class DailyHeroTickPrefix
    {
        private static bool Prefix(Hero hero)
        {
            if (hero.IsPrisoner && hero.PartyBelongedToAsPrisoner?.MobileParty != null && hero != Hero.MainHero && hero.PartyBelongedToAsPrisoner.MobileParty.IsCurrentlyAtSea)
            {
                return false; // 在任何海上，直接熔断，不让跑
            }
            return true;
        }
    }

    // 2. 拦截每小时的超员小兵和领主扣除
    [HarmonyPatch(typeof(PrisonerReleaseCampaignBehavior), "HourlyPartyTick")]
    public class HourlyPartyTickPrefix
    {
        private static bool Prefix(MobileParty mobileParty)
        {
            // 安全防护：确保部队不为空，且当前在海上航行
            if (mobileParty != null && mobileParty.IsCurrentlyAtSea)
            {
                return false; // 直接熔断原版的每小时扣除逻辑，大海上俘虏超员也不会逃跑
            }
            return true;
        }
    }
}
