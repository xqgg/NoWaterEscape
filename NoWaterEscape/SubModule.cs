using HarmonyLib;
using TaleWorlds.MountAndBlade;

namespace NoWaterEscape;

public class SubModule : MBSubModuleBase
{
    protected override void OnSubModuleLoad()
    {
        base.OnSubModuleLoad();

        // 模组加载时统一注入 Harmony 补丁，扫描本程序集内所有 [HarmonyPatch]
        new Harmony("NoWaterEscape").PatchAll();
    }
}
