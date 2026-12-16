// node seticon.mjs <in.exe> <icon.ico> <out.exe>: every icon group of the exe becomes the .ico, its description "MeebSuite", company MeebCorp (build.sh)
import * as ResEdit from 'resedit';
import fs from 'fs';
const [, , inExe, ico, outExe] = process.argv;
const exe = ResEdit.NtExecutable.from(fs.readFileSync(inExe), { ignoreCert: true });
const res = ResEdit.NtExecutableResource.from(exe);
const groups = ResEdit.Resource.IconGroupEntry.fromEntries(res.entries);
console.log('icon groups', groups.map(g => `${g.id}/${g.lang}: ${g.icons.length}`).join(', '));
const icons = ResEdit.Data.IconFile.from(fs.readFileSync(ico)).icons.map(i => i.data);
for (const g of groups) ResEdit.Resource.IconGroupEntry.replaceIconsForResource(res.entries, g.id, g.lang, icons);
for (const vi of ResEdit.Resource.VersionInfo.fromEntries(res.entries)) {
    for (const lang of vi.getAllLanguagesForStringValues()) {
        vi.setStringValues(lang, { FileDescription: 'MeebSuite', ProductName: 'MeebSuite', CompanyName: 'MeebCorp' });
    }
    vi.outputToResourceEntries(res.entries);
}
res.outputResource(exe);
fs.writeFileSync(outExe, Buffer.from(exe.generate()));
console.log('wrote', outExe);
