# Especificación: Administración de Flota de Bus

## ADDED Requirements

### Requirement: Gestión de conductores y control de horarios
The system SHALL permitir a la empresa de bus crear, editar, listar y desactivar trabajadores/conductores (por cédula) y asignarles horarios de turno diarios o semanales.

#### Scenario: Registro de conductor y asignación de horario
- **WHEN** el administrador de la empresa registra un conductor con su cédula y le asigna un turno (ej. 06:00 a 14:00)
- **THEN** el sistema persiste el conductor vinculado a la empresa y habilita su acceso dentro del horario configurado

### Requirement: Asignación de rutas habituales y desvíos operativos
The system SHALL permitir a la empresa definir rutas con origen, destino, trazado geográfico, tarifa y asignar buses/conductores a rutas habituales, con capacidad de activar desvíos temporales por eventos o cierres viales.

#### Scenario: Activación de ruta alterna por cierre vial
- **WHEN** la empresa marca una ruta habitual con un desvío temporal y publica el nuevo trazado
- **THEN** el sistema actualiza el feed GTFS-Realtime/ruta activa para conductores y pasajeros

### Requirement: Configuración opcional de paradas autorizadas
The system SHALL permitir que cada empresa decida si sus rutas operan con paradas obligatorias predefinidas o libre abordaje en el recorrido, mostrando dichas paradas al pasajero cuando apliquen.

#### Scenario: Ruta con paradas establecidas habilitadas
- **WHEN** una empresa habilita el modo de paradas establecidas y define las coordenadas de cada paradero en la ruta
- **THEN** el sistema expone las paradas en el mapa del pasajero para esa ruta

### Requirement: Tablero de monitoreo de flota en tiempo real
The system SHALL mostrar en el dashboard in-app de la empresa el conteo de conductores activos frente al total de conductores registrados y su ubicación en tiempo real sobre el mapa.

#### Scenario: Visualización de conductores activos en vivo
- **WHEN** el administrador abre el tablero de flota
- **THEN** el sistema muestra el total de conductores, cuántos tienen ruta iniciada y actualiza sus marcadores en el mapa en tiempo real
