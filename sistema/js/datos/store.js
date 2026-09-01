/* store.js — capa de acceso a datos sobre localStorage (simulación CRUD) */
"use strict";

const Store = {
  prefijo: "ia_",
  version: "1.0.0",

  clave(entidad) { return this.prefijo + entidad; },

  leer(entidad) {
    try {
      const bruto = localStorage.getItem(this.clave(entidad));
      if (!bruto) return [];
      const datos = JSON.parse(bruto);
      return Array.isArray(datos) ? datos : [];
    } catch (e) {
      console.error("Error leyendo", entidad, e);
      return [];
    }
  },

  escribir(entidad, lista) {
    localStorage.setItem(this.clave(entidad), JSON.stringify(lista));
    return true;
  },

  /* extrae la parte numérica del sufijo: "MAT-2026I-004" → 4; "E0001" → 1 */
  _extraerNumeros(texto) {
    const cola = String(texto).split("-").pop() || "";
    const num = parseInt(cola.replace(/\D+/g, ""), 10);
    return isNaN(num) ? 0 : num;
  },

  siguienteId(entidad) {
    const lista = this.leer(entidad);
    let max = 0;
    for (const item of lista) {
      const num = this._extraerNumeros(item[ESQUEMA[entidad].id]);
      if (num > max) max = num;
    }
    return max + 1;
  },

  codigoConPrefijo(entidad, ancho = 4) {
    return String(this.siguienteId(entidad)).padStart(ancho, "0");
  },

  /* Devuelve {ok, errores[], registro}. Si pk es true, el código lo aporta el usuario. */
  insertar(entidad, datos) {
    const def = ESQUEMA[entidad];
    const borrador = Object.assign({}, datos);
    /* autogenera el código ANTES de validar, si la entidad no usa código manual */
    if (!def.campos.find(c => c.pk) && !limpiarTexto(borrador[def.id])) {
      borrador[def.id] = this.codigoConPrefijo(entidad);
    }
    const res = this.validar(entidad, borrador, null);
    if (!res.ok) return res;
    const registro = borrador;
    registro.creado = ahoraISO();
    registro.actualizado = ahoraISO();
    const lista = this.leer(entidad);
    lista.push(registro);
    this.escribir(entidad, lista);
    return { ok: true, registro };
  },

  actualizar(entidad, id, cambios) {
    const def = ESQUEMA[entidad];
    const lista = this.leer(entidad);
    const i = lista.findIndex(x => String(x[def.id]) === String(id));
    if (i < 0) return { ok: false, errores: ["Registro no encontrado"] };
    const fusion = Object.assign({}, lista[i], cambios);
    delete fusion[def.id];
    fusion[def.id] = lista[i][def.id];
    const res = this.validar(entidad, fusion, id);
    if (!res.ok) return res;
    fusion.actualizado = ahoraISO();
    lista[i] = fusion;
    this.escribir(entidad, lista);
    return { ok: true, registro: fusion };
  },

  eliminar(entidad, id) {
    const def = ESQUEMA[entidad];
    const lista = this.leer(entidad);
    const i = lista.findIndex(x => String(x[def.id]) === String(id));
    if (i < 0) return { ok: false, errores: ["Registro no encontrado"] };
    lista.splice(i, 1);
    this.escribir(entidad, lista);
    return { ok: true };
  },

  obtener(entidad, id) {
    const def = ESQUEMA[entidad];
    return this.leer(entidad).find(x => String(x[def.id]) === String(id)) || null;
  },

  /* ===== validación según esquema ===== */
  validar(entidad, datos, idExcluir) {
    const def = ESQUEMA[entidad];
    if (!def) return { ok: false, errores: ["Entidad desconocida: " + entidad] };
    const errores = [];
    const lista = this.leer(entidad);

    for (const c of def.campos) {
      let v = datos[c.n];
      if (c.tipo === "bool") v = !!v;
      else v = limpiarTexto(v);

      if (c.req && (v === "" || v == null)) { errores.push(c.et + " es obligatorio"); continue; }
      if (v === "" || v == null) continue;

      if (c.tipo === "number") {
        const num = Number(v);
        if (isNaN(num)) errores.push(c.et + " debe ser numérico");
        else {
          if (c.min != null && num < c.min) errores.push(c.et + " debe ser ≥ " + c.min);
          if (c.max != null && num > c.max) errores.push(c.et + " debe ser ≤ " + c.max);
        }
      }
      if (c.tipo === "date" && !/^\d{4}-\d{2}-\d{2}$/.test(v)) errores.push(c.et + " debe tener formato de fecha");
      if (c.tipo === "time" && !/^\d{2}:\d{2}$/.test(v)) errores.push(c.et + " debe tener formato de hora");
      if (c.tipo === "email" && v && !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(v)) errores.push(c.et + " no es válido");
      if (c.patron && !c.patron.test(v)) errores.push(c.et + " no tiene el formato correcto");
      if (c.opciones && !c.opciones.includes(v)) errores.push(c.et + " no está en la lista permitida");

      if (c.pk) {
        const dup = lista.find(x => String(x[c.n]) === String(v) && String(x[def.id]) !== String(idExcluir ?? ""));
        if (dup) errores.push("El código " + v + " ya existe");
      }
    }

    /* unicidad de DNI en estudiantes */
    if (entidad === "estudiantes" && datos.dni) {
      const defId = def.id;
      const dup = lista.find(x => x.dni === limpiarTexto(datos.dni) && String(x[defId]) !== String(idExcluir ?? ""));
      if (dup) errores.push("El DNI ya está registrado");
    }
    if (entidad === "usuarios" && datos.usuario) {
      const dup = lista.find(x => x.usuario === limpiarTexto(datos.usuario) && String(x.codigo) !== String(idExcluir ?? ""));
      if (dup) errores.push("El nombre de usuario ya existe");
    }
    return { ok: errores.length === 0, errores };
  },

  /* ===== utilidades ===== */
  buscar(entidad, filtroFn) { return this.leer(entidad).filter(filtroFn); },

  vaciarTodo() {
    Object.keys(localStorage)
      .filter(k => k.startsWith(this.prefijo))
      .forEach(k => localStorage.removeItem(k));
  }
};
