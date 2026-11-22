import type AbilityConstant from "@ohos:app.ability.AbilityConstant";
import ConfigurationConstant from "@ohos:app.ability.ConfigurationConstant";
import UIAbility from "@ohos:app.ability.UIAbility";
import type Want from "@ohos:app.ability.Want";
import hilog from "@ohos:hilog";
import type window from "@ohos:window";
class BjcCov {
    coverage: {
        [key: string]: string | number;
    };
    constructor(covData: object) {
        const gcv = "__coverage__";
        let coverage = globalThis[gcv] || (globalThis[gcv] = {});
        if (!coverage[covData.path] && true) {
            coverage[covData.path] = covData;
        }
        this.coverage = coverage[covData.path];
    }
    instrumentFunction(func: number) {
        this.coverage.functions[func].count++;
        this.coverage.functions[func].regions[0].count++;
    }
    instrumentRegion(func: number, region: number) {
        this.coverage.functions[func].regions[region].count++;
    }
    instrumentReturn(func: number, retIdx: number) {
        this.coverage.functions[func].returnes[retIdx].count++;
    }
    instrumentBranch(func: number, branch: number, trueOrFalse: boolean) {
        if (trueOrFalse) {
            this.coverage.functions[func].branches[branch].trueCount++;
            for (let r of Object.values(this.coverage.functions[func].branches[branch].group)) {
                if (r !== branch) {
                    this.coverage.functions[func].branches[r as number].falseCount++;
                }
            }
        }
        else {
            this.coverage.functions[func].branches[branch].falseCount++;
        }
    }
}
let bjccovmws3t15i = new BjcCov({ version: "bjc v1.0.0", versionCode: 10000, path: "entry/src/main/ets/entryability/EntryAbility.ets", hash: "ef9723c7619764a7ae562754876426cc3e2b329e85c6198f696d52dcfb3d07a8", lineCnt: 45, count: 0, projectPath: "", projectPathHash: "9eeefd92673ccfdb5a28bc6e00e8428ed511f375c14fd94dbe87ae42fc16e0e2", functions: { 0: { name: "EntryAbility.onCreate", count: 0, regions: { 0: { startLoc: { line: 8, col: 3 }, endLoc: { line: 12, col: 4 }, count: 0, ignored: 0 }, 1: { startLoc: { line: 10, col: 5 }, endLoc: { line: 12, col: 4 }, count: 0, ignored: 0 } }, branches: {}, ignored: 0, index: 0 }, 1: { name: "EntryAbility.onDestroy", count: 0, regions: { 0: { startLoc: { line: 14, col: 3 }, endLoc: { line: 16, col: 4 }, count: 0, ignored: 0 }, 1: { startLoc: { line: 15, col: 5 }, endLoc: { line: 16, col: 4 }, count: 0, ignored: 0 } }, branches: {}, ignored: 0, index: 1 }, 2: { name: "EntryAbility.onWindowStageCreate", count: 0, regions: { 0: { startLoc: { line: 18, col: 3 }, endLoc: { line: 29, col: 4 }, count: 0, ignored: 0 }, 1: { startLoc: { line: 20, col: 5 }, endLoc: { line: 29, col: 4 }, count: 0, ignored: 0 }, 2: { startLoc: { line: 27, col: 7 }, endLoc: { line: 28, col: 6 }, count: 0, ignored: 0 }, 3: { startLoc: { line: 25, col: 9 }, endLoc: { line: 26, col: 8 }, count: 0, ignored: 0 } }, branches: {}, ignored: 0, index: 2 }, 3: { name: "anonymous_0", count: 0, regions: { 0: { startLoc: { line: 22, col: 44 }, endLoc: { line: 28, col: 6 }, count: 0, ignored: 0 }, 1: { startLoc: { line: 23, col: 21 }, endLoc: { line: 26, col: 8 }, count: 0, ignored: 0 } }, branches: { 0: { startLoc: { line: 23, col: 11 }, endLoc: { line: 23, col: 19 }, trueCount: 0, falseCount: 0, group: {}, ignored: 0 } }, ignored: 0, index: 3 }, 4: { name: "EntryAbility.onWindowStageDestroy", count: 0, regions: { 0: { startLoc: { line: 31, col: 3 }, endLoc: { line: 34, col: 4 }, count: 0, ignored: 0 }, 1: { startLoc: { line: 33, col: 5 }, endLoc: { line: 34, col: 4 }, count: 0, ignored: 0 } }, branches: {}, ignored: 0, index: 4 }, 5: { name: "EntryAbility.onForeground", count: 0, regions: { 0: { startLoc: { line: 36, col: 3 }, endLoc: { line: 39, col: 4 }, count: 0, ignored: 0 }, 1: { startLoc: { line: 38, col: 5 }, endLoc: { line: 39, col: 4 }, count: 0, ignored: 0 } }, branches: {}, ignored: 0, index: 5 }, 6: { name: "EntryAbility.onBackground", count: 0, regions: { 0: { startLoc: { line: 41, col: 3 }, endLoc: { line: 44, col: 4 }, count: 0, ignored: 0 }, 1: { startLoc: { line: 43, col: 5 }, endLoc: { line: 44, col: 4 }, count: 0, ignored: 0 } }, branches: {}, ignored: 0, index: 6 } }, exeLine: { 0: 1, 1: 2, 2: 3, 3: 5, 4: 7, 5: 8, 6: 10, 7: 11, 8: 14, 9: 15, 10: 18, 11: 20, 12: 22, 13: 23, 14: 24, 15: 25, 16: 27, 17: 31, 18: 33, 19: 36, 20: 38, 21: 41, 22: 43 } });
const DOMAIN = 0x0000;
export default class EntryAbility extends UIAbility {
    onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
        bjccovmws3t15i.instrumentFunction(0);
        bjccovmws3t15i.instrumentRegion(0, 1);
        // 阶段 1：强制浅色模式，避免深色模式下默认文字色为白色导致白底白字看不见
        this.context.getApplicationContext().setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT);
        hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onCreate');
    }
    onDestroy(): void {
        bjccovmws3t15i.instrumentFunction(1);
        bjccovmws3t15i.instrumentRegion(1, 1);
        hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onDestroy');
    }
    onWindowStageCreate(windowStage: window.WindowStage): void {
        bjccovmws3t15i.instrumentFunction(2);
        bjccovmws3t15i.instrumentRegion(2, 1);
        // Main window is created, set main page for this ability
        hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onWindowStageCreate');
        windowStage.loadContent('pages/Index', (err) => {
            bjccovmws3t15i.instrumentFunction(3);
            if (err.code) {
                bjccovmws3t15i.instrumentBranch(3, 0, true);
                bjccovmws3t15i.instrumentRegion(3, 1);
                hilog.error(DOMAIN, 'testTag', 'Failed to load the content. Cause: %{public}s', JSON.stringify(err));
                bjccovmws3t15i.instrumentRegion(2, 3);
                return;
            }
            else {
                bjccovmws3t15i.instrumentBranch(3, 0, false);
            }
            bjccovmws3t15i.instrumentRegion(2, 2);
            hilog.info(DOMAIN, 'testTag', 'Succeeded in loading the content.');
        });
    }
    onWindowStageDestroy(): void {
        bjccovmws3t15i.instrumentFunction(4);
        bjccovmws3t15i.instrumentRegion(4, 1);
        // Main window is destroyed, release UI related resources
        hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onWindowStageDestroy');
    }
    onForeground(): void {
        bjccovmws3t15i.instrumentFunction(5);
        bjccovmws3t15i.instrumentRegion(5, 1);
        // Ability has brought to foreground
        hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onForeground');
    }
    onBackground(): void {
        bjccovmws3t15i.instrumentFunction(6);
        bjccovmws3t15i.instrumentRegion(6, 1);
        // Ability has back to background
        hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onBackground');
    }
}
