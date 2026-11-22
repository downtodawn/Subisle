import hilog from "@ohos:hilog";
import BackupExtensionAbility from "@ohos:application.BackupExtensionAbility";
import type { BundleVersion } from "@ohos:application.BackupExtensionAbility";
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
let bjccovmws3t152 = new BjcCov({ version: "bjc v1.0.0", versionCode: 10000, path: "entry/src/main/ets/entrybackupability/EntryBackupAbility.ets", hash: "e005230e90b4751995be7cfbbaca8efe9c353ab3ced3f6584d9ab19894cd0906", lineCnt: 16, count: 0, projectPath: "", projectPathHash: "9eeefd92673ccfdb5a28bc6e00e8428ed511f375c14fd94dbe87ae42fc16e0e2", functions: { 0: { name: "EntryBackupAbility.onBackup", count: 0, regions: { 0: { startLoc: { line: 7, col: 3 }, endLoc: { line: 10, col: 4 }, count: 0, ignored: 0 }, 1: { startLoc: { line: 8, col: 5 }, endLoc: { line: 10, col: 4 }, count: 0, ignored: 0 } }, branches: {}, ignored: 0, index: 0 }, 1: { name: "EntryBackupAbility.onRestore", count: 0, regions: { 0: { startLoc: { line: 12, col: 3 }, endLoc: { line: 15, col: 4 }, count: 0, ignored: 0 }, 1: { startLoc: { line: 13, col: 5 }, endLoc: { line: 15, col: 4 }, count: 0, ignored: 0 } }, branches: {}, ignored: 0, index: 1 } }, exeLine: { 0: 1, 1: 2, 2: 4, 3: 6, 4: 7, 5: 8, 6: 9, 7: 12, 8: 13, 9: 14 } });
const DOMAIN = 0x0000;
export default class EntryBackupAbility extends BackupExtensionAbility {
    async onBackup() {
        bjccovmws3t152.instrumentFunction(0);
        bjccovmws3t152.instrumentRegion(0, 1);
        hilog.info(DOMAIN, 'testTag', 'onBackup ok');
        await Promise.resolve();
    }
    async onRestore(bundleVersion: BundleVersion) {
        bjccovmws3t152.instrumentFunction(1);
        bjccovmws3t152.instrumentRegion(1, 1);
        hilog.info(DOMAIN, 'testTag', 'onRestore ok %{public}s', JSON.stringify(bundleVersion));
        await Promise.resolve();
    }
}
