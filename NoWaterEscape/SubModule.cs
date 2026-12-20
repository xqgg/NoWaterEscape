using HarmonyLib;
using System.Runtime.CompilerServices;
using TaleWorlds.MountAndBlade;

namespace NoWaterEscape;

public class SubModule : MBSubModuleBase
{
    // 禁止内联：Release 优化下 OnSubModuleLoad 被内联进 BLSE 动态 patch 方法会改变调用栈
    [MethodImpl(MethodImplOptions.NoInlining)]
    protected override void OnSubModuleLoad()
    {
        base.OnSubModuleLoad();

        // 显式传入程序集，扫描本程序集内所有 [HarmonyPatch]
        // 无参 PatchAll() 靠 new StackTrace() 反推调用方程序集，Release 优化下栈帧被内联后拿不到程序集会抛空引用
        new Harmony("NoWaterEscape").PatchAll(typeof(SubModule).Assembly);
    }
}
