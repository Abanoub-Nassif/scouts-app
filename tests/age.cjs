const fs=require('fs'),vm=require('vm'),assert=require('node:assert/strict');
const source=fs.readFileSync('ui.js','utf8');const start=source.indexOf('function ageFromBirth');const end=source.indexOf('function openM');
const c={Date};vm.createContext(c);vm.runInContext(source.slice(start,end),c);
for(const [birth,today,expected] of [['2010-12-01',[2026,10,30],15],['2010-11-30',[2026,10,30],16],['2010-03-12',[2026,2,11],15],['2010-03-12',[2026,2,12],16],['12/03/2010',[2026,10,30],null],['2010-02-30',[2026,10,30],null],['',[2026,10,30],null]])assert.equal(c.ageFromBirth(birth,new Date(...today)),expected,birth);
console.log('age regression: 7 passed');
