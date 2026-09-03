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
  console.log('E0004 fotoEstado:', Store.obtener('estudiantes','E0004').fotoEstado);
  console.log('tramites:', Store.leer('tramites').length, '| carnes:', Store.leer('carnes').length, '| pagos:', Store.leer('pagos').length);
  console.log('usuario demo:', Sesion.entrar('74296138','74296138').ok ? Sesion.usuario.nombre : 'FALLO LOGIN');

  console.log('--- FLUJO E0006 (sin usuario; tramite simulado por secretaria) ---');
  Sesion.entrar('secretaria','sec123');
  const m6 = Matriculas.deEstudiante('E0006','2026-I');
  if (m6) Matriculas.anular(m6.codigo);
  const t = Matriculas.iniciarTramite('E0006', {carrera:'ADM',ciclo:'C1',turno:'M',tipo:'Ordinaria'});
  console.log('1) iniciarTramite:', t.ok ? t.registro.codigo + ' (' + t.registro.estado + ')' : t.errores.join(';'));
  const v = Pagos.subirVoucher('E0006','data:image/png;base64,iVBORw0KGgo=');
  console.log('2) subirVoucher:', v.ok ? v.registro.voucherEstado : v.errores.join(';'));
  const f = EstudiantesNegocio.subirFoto('E0006','data:image/jpeg;base64,/9j/4AAQSkZJRg==');
  console.log('3) subirFoto:', f.ok ? f.registro.fotoEstado : f.errores.join(';'));
  Sesion.entrar('tesoreria','tes123');
  const vp = Pagos.vouchersPendientes().find(x => x.estudiante === 'E0006');
  console.log('4) validarVoucher:', vp ? (Pagos.validarVoucher(vp.codigo,true,'').ok ? 'Aprobado' : 'error') : 'VACIA');
  Sesion.entrar('secretaria','sec123');
  console.log('5) aprobarFoto:', EstudiantesNegocio.aprobarFoto('E0006').ok ? 'Aprobada' : 'error');
  const m6b = Matriculas.deEstudiante('E0006','2026-I');
  console.log('6) estado:', m6b.estado, '| voucherOk:', m6b.voucherOk, '| fotoOk:', m6b.fotoOk);
  console.log('7) darConformidad:', Matriculas.darConformidad(m6b.codigo).ok ? 'Matriculado' : 'error');
  console.log('8) notificaciones E0006:', Notificaciones.delEstudiante('E0006').length);
})()
`)(globalThis);
