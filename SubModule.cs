using HarmonyLib;
using TaleWorlds.MountAndBlade;

namespace NoWaterEscape
{
    // 继承骑砍2官方的模组基础类
    public class SubModule : MBSubModuleBase
    {
        // 1. 最安全的打补丁时机：模组初次加载
        protected override void OnSubModuleLoad()
        {
            base.OnSubModuleLoad();

            // 注入你的新模组唯一标识符
            Harmony harmony = new Harmony("NoWaterEscape");

            // 自动扫描并加载 TickPrefix.cs 里的所有 [HarmonyPatch] 拦截逻辑
            harmony.PatchAll();
        }

        // 2. 原版的其他周期函数保持干净即可，不需要在里面写任何逻辑
        protected override void OnSubModuleUnloaded()
        {
            base.OnSubModuleUnloaded();
        }

        protected override void OnBeforeInitialModuleScreenSetAsRoot()
        {
            base.OnBeforeInitialModuleScreenSetAsRoot();
        }
    }
}
