using HarmonyLib;
using TaleWorlds.CampaignSystem;
using TaleWorlds.CampaignSystem.CampaignBehaviors;
using TaleWorlds.CampaignSystem.Party;

namespace NoWaterEscape;

/// <summary>
/// 海上部队中的俘虏不会越狱：拦截原版 PrisonerReleaseCampaignBehavior 的每日/每小时逃跑判定。
/// </summary>
[HarmonyPatch(typeof(PrisonerReleaseCampaignBehavior), "DailyHeroTick")]
public class DailyHeroTickPrefix
{
    private static bool Prefix(Hero hero)
    {
        // 领主/英雄俘虏在海上时直接短路，不让其按每日判定逃离
        if (hero.IsPrisoner && hero != Hero.MainHero && hero.PartyBelongedToAsPrisoner?.MobileParty is { IsCurrentlyAtSea: true })
        {
            return false;
        }
        return true;
    }
}

/// <summary>
/// 拦截 PrisonerReleaseCampaignBehavior.HourlyPartyTick：海上航行期间不做每小时的俘虏超员扣除/逃跑判定。
/// </summary>
[HarmonyPatch(typeof(PrisonerReleaseCampaignBehavior), "HourlyPartyTick")]
public class HourlyPartyTickPrefix
{
    private static bool Prefix(MobileParty mobileParty)
    {
        if (mobileParty != null && mobileParty.IsCurrentlyAtSea)
        {
            return false;
        }
        return true;
    }
}
