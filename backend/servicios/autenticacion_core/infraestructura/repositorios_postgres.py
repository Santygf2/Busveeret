"""Adaptadores de persistencia PostgreSQL/PostGIS e índices únicos del Módulo 01."""

from typing import Any

from compartido.infraestructura.persistencia import ConflictoUnicidad

from compartido.dominio.excepciones import ErrorConflicto
from compartido.dominio.roles import (
    EstadoConductorParticular,
    EstadoSolicitudAprobacion,
    EstadoSuscripcionEmpresa,
    RolUsuario,
)
from servicios.autenticacion_core.dominio.entidades import (
    ConductorBusRegistro,
    DocumentoCertificado,
    Empresa,
    SolicitudAprobacion,
    SuscripcionWompi,
    Usuario,
)
from servicios.autenticacion_core.dominio.puertos import (
    PuertoRepositorioConductoresBus,
    PuertoRepositorioEmpresas,
    PuertoRepositorioSolicitudesAprobacion,
    PuertoRepositorioSuscripcionesWompi,
    PuertoRepositorioUsuarios,
)


class RepositorioUsuariosPostgres(PuertoRepositorioUsuarios):
    """Implementación PostgreSQL/PostGIS de `PuertoRepositorioUsuarios`."""

    def __init__(self, base_datos: Any) -> None:
        self._coleccion = base_datos["usuarios"]

    @staticmethod
    def _a_documento(usuario: Usuario) -> dict[str, Any]:
        return {
            "id": usuario.id,
            "correo": usuario.correo,
            "nombre_completo": usuario.nombre_completo,
            "hash_contrasena": usuario.hash_contrasena,
            "roles_habilitados": [r.value for r in usuario.roles_habilitados],
            "rol_activo": usuario.rol_activo.value,
            "estado_conductor_particular": usuario.estado_conductor_particular.value,
            "empresa_id": usuario.empresa_id,
            "oauth_proveedores": usuario.oauth_proveedores,
            "activo": usuario.activo,
            "creado_en": usuario.creado_en,
            "actualizado_en": usuario.actualizado_en,
        }

    @staticmethod
    def _a_entidad(doc: dict[str, Any] | None) -> Usuario | None:
        if doc is None:
            return None
        return Usuario(
            id=str(doc["id"]),
            correo=doc["correo"],
            nombre_completo=doc.get("nombre_completo", ""),
            hash_contrasena=doc.get("hash_contrasena"),
            roles_habilitados=[
                RolUsuario(r) for r in doc.get("roles_habilitados", ["pasajero"])
            ],
            rol_activo=RolUsuario(doc.get("rol_activo", "pasajero")),
            estado_conductor_particular=EstadoConductorParticular(
                doc.get("estado_conductor_particular", "no_solicitado")
            ),
            empresa_id=doc.get("empresa_id"),
            oauth_proveedores=dict(doc.get("oauth_proveedores", {})),
            activo=bool(doc.get("activo", True)),
            creado_en=doc["creado_en"],
            actualizado_en=doc["actualizado_en"],
        )

    async def crear(self, usuario: Usuario) -> Usuario:
        try:
            await self._coleccion.insertar(self._a_documento(usuario))
        except ConflictoUnicidad as exc:
            raise ErrorConflicto(
                "Ya existe un usuario registrado con ese correo.",
                codigo="CORREO_DUPLICADO",
            ) from exc
        return usuario

    async def actualizar(self, usuario: Usuario) -> Usuario:
        await self._coleccion.actualizar({"id": usuario.id}, self._a_documento(usuario))
        return usuario

    async def buscar_por_id(self, usuario_id: str) -> Usuario | None:
        return self._a_entidad(await self._coleccion.obtener({"id": usuario_id}))

    async def buscar_por_correo(self, correo: str) -> Usuario | None:
        return self._a_entidad(
            await self._coleccion.obtener({"correo": correo.strip().lower()})
        )

    async def buscar_por_oauth(
        self, proveedor: str, proveedor_usuario_id: str
    ) -> Usuario | None:
        doc = await self._coleccion.obtener(
            {f"oauth_proveedores.{proveedor}": proveedor_usuario_id}
        )
        return self._a_entidad(doc)


class RepositorioEmpresasPostgres(PuertoRepositorioEmpresas):
    """Implementación PostgreSQL/PostGIS de `PuertoRepositorioEmpresas`."""

    def __init__(self, base_datos: Any) -> None:
        self._coleccion = base_datos["empresas"]

    @staticmethod
    def _a_documento(empresa: Empresa) -> dict[str, Any]:
        return {
            "id": empresa.id,
            "razon_social": empresa.razon_social,
            "nit": empresa.nit,
            "codigo_empresa": empresa.codigo_empresa,
            "correo": empresa.correo,
            "telefono": empresa.telefono,
            "direccion": empresa.direccion,
            "estado_suscripcion": empresa.estado_suscripcion.value,
            "suscripcion_vigente_hasta": empresa.suscripcion_vigente_hasta,
            "motivo_suspension": empresa.motivo_suspension,
            "creada_en": empresa.creada_en,
            "actualizada_en": empresa.actualizada_en,
        }

    @staticmethod
    def _a_entidad(doc: dict[str, Any] | None) -> Empresa | None:
        if doc is None:
            return None
        return Empresa(
            id=str(doc["id"]),
            razon_social=doc["razon_social"],
            nit=doc["nit"],
            codigo_empresa=doc["codigo_empresa"],
            correo=doc["correo"],
            telefono=doc["telefono"],
            direccion=doc["direccion"],
            estado_suscripcion=EstadoSuscripcionEmpresa(doc["estado_suscripcion"]),
            suscripcion_vigente_hasta=doc.get("suscripcion_vigente_hasta"),
            motivo_suspension=doc.get("motivo_suspension"),
            creada_en=doc["creada_en"],
            actualizada_en=doc["actualizada_en"],
        )

    async def crear(self, empresa: Empresa) -> Empresa:
        try:
            await self._coleccion.insertar(self._a_documento(empresa))
        except ConflictoUnicidad as exc:
            raise ErrorConflicto(
                "Ya existe una empresa con el mismo NIT o código de empresa.",
                codigo="EMPRESA_DUPLICADA",
            ) from exc
        return empresa

    async def actualizar(self, empresa: Empresa) -> Empresa:
        await self._coleccion.actualizar({"id": empresa.id}, self._a_documento(empresa))
        return empresa

    async def buscar_por_id(self, empresa_id: str) -> Empresa | None:
        return self._a_entidad(await self._coleccion.obtener({"id": empresa_id}))

    async def buscar_por_nit(self, nit: str) -> Empresa | None:
        return self._a_entidad(await self._coleccion.obtener({"nit": nit.strip()}))

    async def buscar_por_codigo(self, codigo_empresa: str) -> Empresa | None:
        return self._a_entidad(
            await self._coleccion.obtener(
                {"codigo_empresa": codigo_empresa.strip().upper()}
            )
        )

    async def listar_todas(self, estado: str | None = None) -> list[Empresa]:
        filtro: dict[str, Any] = {}
        if estado:
            filtro["estado_suscripcion"] = estado
        docs = await self._coleccion.listar(filtro, limite=500, orden="creada_en")
        return [ent for doc in docs if (ent := self._a_entidad(doc)) is not None]


class RepositorioSuscripcionesWompiPostgres(PuertoRepositorioSuscripcionesWompi):
    """Implementación PostgreSQL/PostGIS de `PuertoRepositorioSuscripcionesWompi`."""

    def __init__(self, base_datos: Any) -> None:
        self._coleccion = base_datos["suscripciones_wompi"]

    @staticmethod
    def _a_documento(s: SuscripcionWompi) -> dict[str, Any]:
        return {
            "id": s.id,
            "empresa_id": s.empresa_id,
            "referencia_pago": s.referencia_pago,
            "transaccion_wompi_id": s.transaccion_wompi_id,
            "monto_cop": s.monto_cop,
            "estado": s.estado,
            "url_checkout": s.url_checkout,
            "vigente_hasta": s.vigente_hasta,
            "payload_webhook": s.payload_webhook,
            "intentos_auditoria": s.intentos_auditoria,
            "creada_en": s.creada_en,
            "actualizada_en": s.actualizada_en,
        }

    @staticmethod
    def _a_entidad(doc: dict[str, Any] | None) -> SuscripcionWompi | None:
        if doc is None:
            return None
        return SuscripcionWompi(
            id=str(doc["id"]),
            empresa_id=doc["empresa_id"],
            referencia_pago=doc["referencia_pago"],
            transaccion_wompi_id=doc.get("transaccion_wompi_id"),
            monto_cop=int(doc["monto_cop"]),
            estado=doc["estado"],
            url_checkout=doc.get("url_checkout"),
            vigente_hasta=doc.get("vigente_hasta"),
            payload_webhook=doc.get("payload_webhook"),
            intentos_auditoria=list(doc.get("intentos_auditoria", [])),
            creada_en=doc["creada_en"],
            actualizada_en=doc["actualizada_en"],
        )

    async def crear(self, suscripcion: SuscripcionWompi) -> SuscripcionWompi:
        try:
            await self._coleccion.insertar(self._a_documento(suscripcion))
        except ConflictoUnicidad as exc:
            raise ErrorConflicto(
                "La referencia de pago Wompi ya existe.",
                codigo="REFERENCIA_WOMPI_DUPLICADA",
            ) from exc
        return suscripcion

    async def actualizar(self, suscripcion: SuscripcionWompi) -> SuscripcionWompi:
        await self._coleccion.actualizar(
            {"id": suscripcion.id}, self._a_documento(suscripcion)
        )
        return suscripcion

    async def buscar_por_referencia(
        self, referencia_pago: str
    ) -> SuscripcionWompi | None:
        return self._a_entidad(
            await self._coleccion.obtener({"referencia_pago": referencia_pago})
        )

    async def listar_por_empresa(self, empresa_id: str) -> list[SuscripcionWompi]:
        docs = await self._coleccion.listar(
            {"empresa_id": empresa_id}, limite=100, orden="creada_en"
        )
        return [ent for doc in docs if (ent := self._a_entidad(doc)) is not None]


class RepositorioSolicitudesAprobacionPostgres(PuertoRepositorioSolicitudesAprobacion):
    """Implementación PostgreSQL/PostGIS de `PuertoRepositorioSolicitudesAprobacion`."""

    def __init__(self, base_datos: Any) -> None:
        self._coleccion = base_datos["solicitudes_aprobacion"]

    @staticmethod
    def _a_documento(s: SolicitudAprobacion) -> dict[str, Any]:
        return {
            "id": s.id,
            "usuario_id": s.usuario_id,
            "documentos": [
                {
                    "tipo": d.tipo,
                    "url": d.url,
                    "clave": d.clave,
                    "hash_sha256": d.hash_sha256,
                    "nombre_archivo": d.nombre_archivo,
                }
                for d in s.documentos
            ],
            "estado": s.estado.value,
            "motivo_rechazo": s.motivo_rechazo,
            "revisado_por": s.revisado_por,
            "fecha_revision": s.fecha_revision,
            "creada_en": s.creada_en,
            "actualizada_en": s.actualizada_en,
        }

    @staticmethod
    def _a_entidad(doc: dict[str, Any] | None) -> SolicitudAprobacion | None:
        if doc is None:
            return None
        return SolicitudAprobacion(
            id=str(doc["id"]),
            usuario_id=doc["usuario_id"],
            documentos=[
                DocumentoCertificado(
                    tipo=d["tipo"],
                    url=d["url"],
                    clave=d["clave"],
                    hash_sha256=d["hash_sha256"],
                    nombre_archivo=d["nombre_archivo"],
                )
                for d in doc.get("documentos", [])
            ],
            estado=EstadoSolicitudAprobacion(doc["estado"]),
            motivo_rechazo=doc.get("motivo_rechazo"),
            revisado_por=doc.get("revisado_por"),
            fecha_revision=doc.get("fecha_revision"),
            creada_en=doc["creada_en"],
            actualizada_en=doc["actualizada_en"],
        )

    async def crear(self, solicitud: SolicitudAprobacion) -> SolicitudAprobacion:
        await self._coleccion.insertar(self._a_documento(solicitud))
        return solicitud

    async def actualizar(self, solicitud: SolicitudAprobacion) -> SolicitudAprobacion:
        await self._coleccion.actualizar(
            {"id": solicitud.id}, self._a_documento(solicitud)
        )
        return solicitud

    async def buscar_por_id(self, solicitud_id: str) -> SolicitudAprobacion | None:
        return self._a_entidad(await self._coleccion.obtener({"id": solicitud_id}))

    async def buscar_ultima_por_usuario(
        self, usuario_id: str
    ) -> SolicitudAprobacion | None:
        docs = await self._coleccion.listar(
            {"usuario_id": usuario_id}, limite=1, orden="creada_en"
        )
        return self._a_entidad(docs[0]) if docs else None

    async def listar(self, estado: str | None = None) -> list[SolicitudAprobacion]:
        filtro: dict[str, Any] = {}
        if estado:
            filtro["estado"] = estado
        docs = await self._coleccion.listar(filtro, limite=500, orden="creada_en")
        return [ent for doc in docs if (ent := self._a_entidad(doc)) is not None]


class RepositorioConductoresBusPostgres(PuertoRepositorioConductoresBus):
    """Implementación PostgreSQL/PostGIS para lectura/alta básica en `conductores_bus`."""

    def __init__(self, base_datos: Any) -> None:
        self._coleccion = base_datos["conductores_bus"]

    @staticmethod
    def _a_entidad(doc: dict[str, Any] | None) -> ConductorBusRegistro | None:
        if doc is None:
            return None
        return ConductorBusRegistro(
            id=str(doc["id"]),
            empresa_id=doc["empresa_id"],
            cedula=doc["cedula"],
            nombre=doc.get("nombre", ""),
            activo=bool(doc.get("activo", True)),
        )

    async def buscar_por_empresa_y_cedula(
        self,
        empresa_id: str,
        cedula: str,
    ) -> ConductorBusRegistro | None:
        doc = await self._coleccion.obtener(
            {"empresa_id": empresa_id, "cedula": cedula.strip()}
        )
        return self._a_entidad(doc)

    async def crear(self, conductor: ConductorBusRegistro) -> ConductorBusRegistro:
        try:
            await self._coleccion.insertar(
                {
                    "id": conductor.id,
                    "empresa_id": conductor.empresa_id,
                    "cedula": conductor.cedula.strip(),
                    "nombre": conductor.nombre.strip(),
                    "activo": conductor.activo,
                }
            )
        except ConflictoUnicidad as exc:
            raise ErrorConflicto(
                "Ya existe un conductor con esa cédula en esta empresa.",
                codigo="CONDUCTOR_BUS_DUPLICADO",
            ) from exc
        return conductor
