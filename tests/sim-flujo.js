/* sim-flujo.js — simulación del flujo real del sistema (auditoría, no forma parte de la app) */
"use strict";
const fs = require("fs");
const path = require("path");
const base = path.join(__dirname, "..");
const files = [
  "js/datos/esquema.js", "js/datos/store.js", "js/datos/semillas.js",
  "js/negocio/autenticacion.js", "js/negocio/pagos.js", "js/negocio/matriculas.js",
  "js/negocio/estudiantes.js", "js/negocio/notificaciones.js"
];
const src = files.map(f => fs.readFileSync(path.join(base, f), "utf8")).join("\n");
const shim = 'const __a={};globalThis.localStorage=new Proxy({},{get:(t,k)=>{if(k==="getItem")return key=>(key in __a?__a[key]:null);if(k==="setItem")return(key,v)=>{__a[key]=String(v)};if(k==="removeItem")return key=>{delete __a[key]};return __a[k]},set:(t,k,v)=>{__a[k]=String(v);return true},deleteProperty:(t,k)=>{delete __a[k]},ownKeys:()=>Object.keys(__a),getOwnPropertyDescriptor:(t,k)=>({enumerable:true,configurable:true,writable:true,value:__a[k]})});';
new Function("globalThis", '"use strict";' + shim + src + `
;(function(){
  console.log('--- FLUJO REAL E0001 (usuario demo 74296138) ---');
  console.log('login:', Sesion.entrar('74296138','74296138').ok);
  const m0 = Matriculas.deEstudiante('E0001','2026-I');
  console.log('1) estado inicial matricula E0001:', m0 ? m0.estado + ' / etapa ' + m0.etapa : 'SIN MATRICULA (veria boton Iniciar tramite)');

  console.log('--- FLUJO E0002 (se anula su matricula demo para simular estudiante nuevo) ---');
  Sesion.entrar('secretaria','sec123');
  const m2 = Matriculas.deEstudiante('E0002','2026-I');
  Matriculas.anular(m2.codigo);
  const t = Matriculas.iniciarTramite('E0002', {carrera:'CON',ciclo:'C1',turno:'N',tipo:'Ordinaria'});
  console.log('2) iniciarTramite E0002 (hecho por secretaria en la simulacion; en la UI lo hace el estudiante):', t.ok ? t.registro.codigo + ' (' + t.registro.estado + ')' : t.errores.join(';'));
  const v = Pagos.subirVoucher('E0002','data:image/png;base64,iVBORw0KGgo=');
  console.log('3) subirVoucher:', v.ok ? v.registro.voucherEstado : v.errores.join(';'));
  const f = EstudiantesNegocio.subirFoto('E0002','data:image/jpeg;base64,/9j/4AAQSkZJRg==');
  console.log('4) subirFoto:', f.ok ? f.registro.fotoEstado : f.errores.join(';'));
  const m2b = Matriculas.deEstudiante('E0002','2026-I');
  console.log('5) etapa tras subir ambos:', m2b.etapa, '| voucherOk:', m2b.voucherOk, '| fotoOk:', m2b.fotoOk);

  Sesion.entrar('tesoreria','tes123');
  const vp = Pagos.vouchersPendientes()[0];
  console.log('6) bandeja tesoreria:', vp ? vp.codigo : 'VACIA');
  if (vp) console.log('   validarVoucher:', Pagos.validarVoucher(vp.codigo,true,'').ok ? 'Aprobado' : 'error');
  Sesion.entrar('secretaria','sec123');
  const fp = EstudiantesNegocio.fotosPendientes()[0];
  console.log('7) bandeja secretaria:', fp ? fp.codigo : 'VACIA');
  if (fp) console.log('   aprobarFoto:', EstudiantesNegocio.aprobarFoto(fp.codigo).ok ? 'Aprobada' : 'error');
  const m2c = Matriculas.deEstudiante('E0002','2026-I');
  console.log('8) antes de conformidad:', m2c.estado, '| voucherOk:', m2c.voucherOk, '| fotoOk:', m2c.fotoOk);
  const conf = Matriculas.darConformidad(m2c.codigo);
  console.log('9) darConformidad:', conf.ok ? 'Matriculado' : conf.errores.join(';'));
  console.log('10) notificaciones generadas en todo el flujo:', Store.leer('notificaciones').length);
})()
`)(globalThis);
