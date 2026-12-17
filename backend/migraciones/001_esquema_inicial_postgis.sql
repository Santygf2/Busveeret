BEGIN;
CREATE SCHEMA IF NOT EXISTS extensions;
CREATE EXTENSION IF NOT EXISTS postgis WITH SCHEMA extensions;
CREATE SCHEMA IF NOT EXISTS busveeret;
REVOKE ALL ON SCHEMA busveeret FROM PUBLIC;

-- La extensión puede estar instalada en un esquema distinto en Supabase.
DO $$
BEGIN
    PERFORM set_config('search_path', format('busveeret,%I,pg_catalog', n.nspname), true)
    FROM pg_extension e JOIN pg_namespace n ON n.oid = e.extnamespace
    WHERE e.extname = 'postgis';
END $$;

CREATE TABLE IF NOT EXISTS empresas (
    id uuid PRIMARY KEY, razon_social text NOT NULL, nit text NOT NULL UNIQUE,
    codigo_empresa text NOT NULL UNIQUE, correo text NOT NULL UNIQUE,
    telefono text NOT NULL, direccion text NOT NULL, estado_suscripcion text NOT NULL,
    suscripcion_vigente_hasta timestamptz, motivo_suspension text,
    creada_en timestamptz NOT NULL, actualizada_en timestamptz NOT NULL
);
CREATE TABLE IF NOT EXISTS usuarios (
    id uuid PRIMARY KEY, correo text NOT NULL UNIQUE, nombre_completo text NOT NULL,
    hash_contrasena text, roles_habilitados text[] NOT NULL, rol_activo text NOT NULL,
    estado_conductor_particular text NOT NULL, empresa_id uuid REFERENCES empresas,
    oauth_proveedores jsonb NOT NULL, activo boolean NOT NULL,
    creado_en timestamptz NOT NULL, actualizado_en timestamptz NOT NULL
);
CREATE TABLE IF NOT EXISTS suscripciones_wompi (
    id uuid PRIMARY KEY, empresa_id uuid NOT NULL REFERENCES empresas,
    referencia_pago text NOT NULL UNIQUE, transaccion_wompi_id text, monto_cop bigint NOT NULL,
    estado text NOT NULL, url_checkout text, vigente_hasta timestamptz, payload_webhook jsonb,
    intentos_auditoria jsonb NOT NULL, creada_en timestamptz NOT NULL, actualizada_en timestamptz NOT NULL
);
CREATE TABLE IF NOT EXISTS solicitudes_aprobacion (
    id uuid PRIMARY KEY, usuario_id uuid NOT NULL REFERENCES usuarios, documentos jsonb NOT NULL,
    estado text NOT NULL, motivo_rechazo text, revisado_por uuid REFERENCES usuarios,
    fecha_revision timestamptz, creada_en timestamptz NOT NULL, actualizada_en timestamptz NOT NULL
);
CREATE TABLE IF NOT EXISTS rutas_bus (
    id uuid PRIMARY KEY, empresa_id uuid NOT NULL REFERENCES empresas,
    nombre text NOT NULL, origen text NOT NULL, destino text NOT NULL, tarifa_cop bigint NOT NULL,
    geometria geography(LineString,4326) NOT NULL, duracion_estimada_min integer NOT NULL,
    usa_paradas boolean NOT NULL, desvio_activo jsonb,
    geometria_desvio geography(LineString,4326),
    conductores_asignados uuid[] NOT NULL, activa boolean NOT NULL,
    creada_en timestamptz NOT NULL, actualizada_en timestamptz NOT NULL
);
CREATE TABLE IF NOT EXISTS conductores_bus (
    id uuid PRIMARY KEY, empresa_id uuid NOT NULL REFERENCES empresas,
    cedula text NOT NULL, nombre text NOT NULL, ruta_habitual_id uuid REFERENCES rutas_bus,
    activo boolean NOT NULL, creado_en timestamptz NOT NULL DEFAULT now(),
    actualizado_en timestamptz NOT NULL DEFAULT now(), UNIQUE (empresa_id, cedula)
);
CREATE TABLE IF NOT EXISTS turnos (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(), conductor_id uuid NOT NULL REFERENCES conductores_bus ON DELETE CASCADE,
    orden integer NOT NULL, hora_inicio text NOT NULL, hora_fin text NOT NULL, dia_semana integer,
    UNIQUE (conductor_id, orden)
);
CREATE TABLE IF NOT EXISTS paradas_bus (
    id uuid NOT NULL, ruta_id uuid NOT NULL REFERENCES rutas_bus ON DELETE CASCADE,
    alterna boolean NOT NULL, posicion integer NOT NULL, nombre text NOT NULL, orden integer NOT NULL,
    referencia text, ubicacion geography(Point,4326) NOT NULL,
    PRIMARY KEY (ruta_id, alterna, posicion)
);
CREATE TABLE IF NOT EXISTS viajes_bus_activos (
    id uuid PRIMARY KEY, ruta_id uuid NOT NULL REFERENCES rutas_bus, empresa_id uuid NOT NULL REFERENCES empresas,
    conductor_id uuid NOT NULL REFERENCES conductores_bus, ubicacion_actual geography(Point,4326) NOT NULL,
    velocidad_kmh double precision NOT NULL, rumbo_grados double precision NOT NULL, estado text NOT NULL,
    iniciado_en timestamptz NOT NULL, fin_turno_en timestamptz NOT NULL, finalizado_en timestamptz,
    ultima_actualizacion timestamptz NOT NULL
);
CREATE TABLE IF NOT EXISTS mascotas (
    id uuid PRIMARY KEY, usuario_id uuid NOT NULL REFERENCES usuarios,
    nombre text NOT NULL, especie text NOT NULL, raza text, tamano text NOT NULL, peso_kg double precision,
    url_carnet_vacunas text NOT NULL, clave_carnet_vacunas text NOT NULL, creado_en timestamptz NOT NULL
);
CREATE TABLE IF NOT EXISTS vehiculos_particulares (
    id uuid PRIMARY KEY, conductor_id uuid NOT NULL REFERENCES usuarios,
    placa text NOT NULL UNIQUE, tipo_vehiculo text NOT NULL, capacidad_total integer NOT NULL,
    foto_url text, nombre_conductor text, foto_conductor_url text, estado_aprobacion text NOT NULL,
    creado_en timestamptz NOT NULL
);
CREATE TABLE IF NOT EXISTS rutas_particulares (
    id uuid PRIMARY KEY, conductor_id uuid NOT NULL REFERENCES usuarios, vehiculo_id uuid NOT NULL REFERENCES vehiculos_particulares,
    tipo text NOT NULL, origen_nombre text NOT NULL, destino_nombre text NOT NULL, hora_salida timestamptz,
    geometria geography(LineString,4326) NOT NULL, ubicacion_actual geography(Point,4326),
    precio_individual_cop bigint NOT NULL, capacidad_total integer NOT NULL, cupos_disponibles integer NOT NULL,
    politica_mascotas jsonb NOT NULL, estado text NOT NULL, placa_vehiculo text NOT NULL,
    tipo_vehiculo text NOT NULL, foto_vehiculo_url text, nombre_conductor text, foto_conductor_url text,
    creado_en timestamptz NOT NULL, actualizado_en timestamptz NOT NULL,
    CHECK (cupos_disponibles BETWEEN 0 AND capacidad_total)
);
CREATE TABLE IF NOT EXISTS reservas_particulares (
    id uuid PRIMARY KEY, ruta_id uuid NOT NULL REFERENCES rutas_particulares,
    conductor_id uuid NOT NULL REFERENCES usuarios, pasajero_id uuid NOT NULL REFERENCES usuarios,
    cantidad_personas integer NOT NULL CHECK (cantidad_personas > 0),
    lleva_mascota boolean NOT NULL, mascota_id uuid REFERENCES mascotas ON DELETE SET NULL,
    estado text NOT NULL, nota_pasajero text, creado_en timestamptz NOT NULL, actualizado_en timestamptz NOT NULL
);
CREATE TABLE IF NOT EXISTS reportes_incidentes (
    id uuid PRIMARY KEY, viaje_bus_id uuid NOT NULL REFERENCES viajes_bus_activos,
    ruta_id uuid NOT NULL REFERENCES rutas_bus, empresa_id uuid REFERENCES empresas, usuario_id uuid NOT NULL,
    origen text NOT NULL CHECK (origen IN ('pasajero', 'conductor_bus')),
    pasajero_id uuid GENERATED ALWAYS AS (CASE WHEN origen = 'pasajero' THEN usuario_id END) STORED REFERENCES usuarios,
    conductor_bus_id uuid GENERATED ALWAYS AS (CASE WHEN origen = 'conductor_bus' THEN usuario_id END) STORED REFERENCES conductores_bus,
    tipo_incidente text NOT NULL, descripcion text, ubicacion geography(Point,4326) NOT NULL,
    estado text NOT NULL, motivo_resolucion text, creado_en timestamptz NOT NULL,
    actualizado_en timestamptz NOT NULL, activado_en timestamptz
);
CREATE INDEX IF NOT EXISTS idx_rutas_bus_geometria ON rutas_bus USING gist (geometria);
CREATE INDEX IF NOT EXISTS idx_rutas_bus_desvio ON rutas_bus USING gist (geometria_desvio);
CREATE INDEX IF NOT EXISTS idx_paradas_bus_ubicacion ON paradas_bus USING gist (ubicacion);
CREATE INDEX IF NOT EXISTS idx_viajes_bus_ubicacion ON viajes_bus_activos USING gist (ubicacion_actual);
CREATE INDEX IF NOT EXISTS idx_rutas_particulares_geometria ON rutas_particulares USING gist (geometria);
CREATE INDEX IF NOT EXISTS idx_rutas_particulares_ubicacion ON rutas_particulares USING gist (ubicacion_actual);
CREATE INDEX IF NOT EXISTS idx_reportes_ubicacion ON reportes_incidentes USING gist (ubicacion);
CREATE INDEX IF NOT EXISTS idx_suscripciones_empresa ON suscripciones_wompi (empresa_id, creada_en DESC);
CREATE INDEX IF NOT EXISTS idx_solicitudes_usuario ON solicitudes_aprobacion (usuario_id, creada_en DESC);
CREATE INDEX IF NOT EXISTS idx_solicitudes_estado ON solicitudes_aprobacion (estado);
CREATE INDEX IF NOT EXISTS idx_rutas_bus_empresa ON rutas_bus (empresa_id, activa);
CREATE INDEX IF NOT EXISTS idx_viajes_bus_empresa ON viajes_bus_activos (empresa_id, estado);
CREATE INDEX IF NOT EXISTS idx_viajes_bus_ruta ON viajes_bus_activos (ruta_id, estado);
CREATE INDEX IF NOT EXISTS idx_viajes_bus_conductor ON viajes_bus_activos (conductor_id, estado);
CREATE INDEX IF NOT EXISTS idx_mascotas_usuario ON mascotas (usuario_id);
CREATE INDEX IF NOT EXISTS idx_vehiculos_conductor ON vehiculos_particulares (conductor_id);
CREATE INDEX IF NOT EXISTS idx_rutas_particulares_conductor ON rutas_particulares (conductor_id, estado);
CREATE INDEX IF NOT EXISTS idx_rutas_particulares_tipo ON rutas_particulares (tipo, estado);
CREATE INDEX IF NOT EXISTS idx_reservas_ruta ON reservas_particulares (ruta_id, estado);
CREATE INDEX IF NOT EXISTS idx_reservas_pasajero ON reservas_particulares (pasajero_id, estado);
CREATE INDEX IF NOT EXISTS idx_reportes_ruta ON reportes_incidentes (ruta_id, estado, creado_en);
CREATE INDEX IF NOT EXISTS idx_reportes_viaje ON reportes_incidentes (viaje_bus_id, estado);
COMMIT;
