# Cold Chain Logistics Tracker Contract

A blockchain-based smart contract system for monitoring and verifying temperature-controlled transportation of sensitive cargo such as pharmaceuticals, vaccines, biologics, and perishable foods.

## Overview

This smart contract provides an immutable, transparent system for tracking temperature-sensitive shipments throughout their journey. It features real-time temperature monitoring, automated compliance checking, immutable audit trails, and multi-party authorization controls.

## Key Features

- **Real-time Temperature Monitoring**: Record temperature and humidity readings from IoT sensors at any point during transit
- **Automated Compliance Checking**: Automatically detect and flag temperature threshold violations
- **Immutable Audit Trail**: All events are permanently recorded on the blockchain for regulatory compliance
- **Multi-party Authorization**: Shipper, receiver, and carrier all have appropriate access controls
- **Sensor Certification**: Only authorized and calibrated sensors can submit readings
- **Compliance Reporting**: Calculate compliance rates based on temperature threshold adherence

## Technical Specifications

### Temperature Range
- Minimum: -80.00°C (for ultra-cold storage like certain vaccines)
- Maximum: 60.00°C
- All temperatures stored as integers multiplied by 100 for precision

### Shipment Status Codes
- **0**: Created - Shipment initialized but not started
- **1**: In Transit - Actively being transported
- **2**: Delivered - Successfully completed delivery
- **3**: Compromised - Temperature violations detected

## Core Functions

### Administrative Functions

#### add-sensor
Registers a new IoT temperature sensor for monitoring shipments.

```clarity
(add-sensor (sensor-id (string-ascii 32)) (operator principal))
```

**Parameters:**
- `sensor-id`: Unique identifier for the monitoring device (1-32 characters)
- `operator`: Principal address of the entity responsible for sensor operation

**Authorization**: Contract administrator only

#### revoke-sensor
Revokes certification for a compromised or malfunctioning sensor.

```clarity
(revoke-sensor (sensor-id (string-ascii 32)))
```

**Authorization**: Contract administrator only

### Shipment Management

#### create-shipment
Creates a new temperature-controlled shipment with compliance parameters.

```clarity
(create-shipment 
  (receiver principal)
  (carrier principal)
  (cargo-type (string-ascii 50))
  (min-temp int)
  (max-temp int))
```

**Parameters:**
- `receiver`: Principal address of the destination party
- `carrier`: Principal address of the transport company
- `cargo-type`: Description of goods being transported (1-50 characters)
- `min-temp`: Lower temperature bound in Celsius × 100
- `max-temp`: Upper temperature bound in Celsius × 100

**Returns**: Shipment ID (uint)

**Example**: For a shipment requiring 2-8°C, use min-temp: 200, max-temp: 800

#### add-reading
Records a temperature and humidity reading from an authorized sensor.

```clarity
(add-reading
  (shipment-id uint)
  (temperature int)
  (humidity uint)
  (sensor-id (string-ascii 32))
  (location (string-ascii 100)))
```

**Parameters:**
- `shipment-id`: ID of the shipment being monitored
- `temperature`: Recorded temperature in Celsius × 100
- `humidity`: Relative humidity percentage (0-100)
- `sensor-id`: Unique identifier of the monitoring device
- `location`: GPS coordinates or location description (1-100 characters)

**Returns**: Reading ID (uint)

**Behavior**: Automatically flags violations and updates shipment status if temperature exceeds thresholds

#### update-status
Updates the lifecycle status of a shipment.

```clarity
(update-status (shipment-id uint) (new-status uint))
```

**Authorization**: Shipper, receiver, or carrier only

### Read-Only Functions

#### get-shipment
Retrieves complete information about a specific shipment.

```clarity
(get-shipment (shipment-id uint))
```

**Returns**: Shipment data including shipper, receiver, carrier, cargo type, temperature thresholds, status, violation count, and timestamps

#### get-reading
Retrieves a specific temperature reading for a shipment.

```clarity
(get-reading (shipment-id uint) (reading-id uint))
```

**Returns**: Reading data including temperature, humidity, timestamp, sensor ID, location, and violation flag

#### has-violations
Checks if a shipment has experienced any temperature violations.

```clarity
(has-violations (shipment-id uint))
```

**Returns**: Boolean indicating if violations have occurred

#### get-reading-count
Returns the total number of readings recorded for a shipment.

```clarity
(get-reading-count (shipment-id uint))
```

#### is-sensor-certified
Checks if a sensor is currently certified for use.

```clarity
(is-sensor-certified (sensor-id (string-ascii 32)))
```

#### get-compliance-rate
Calculates the percentage of readings that were within acceptable thresholds.

```clarity
(get-compliance-rate (shipment-id uint))
```

**Returns**: Compliance rate as a percentage (0-100)

#### get-audit-event
Retrieves a specific audit event by its ID.

```clarity
(get-audit-event (event-id uint))
```

## Data Structures

### Shipment Record
- shipper: Principal address of initiating party
- receiver: Principal address of destination party
- carrier: Principal address of transport company
- cargo-type: Description of goods
- min-temp: Lower temperature bound
- max-temp: Upper temperature bound
- created-at: Block height of creation
- status: Current lifecycle status
- violation-count: Number of threshold breaches
- last-updated: Block height of most recent update

### Sensor Reading
- temperature: Recorded temperature
- humidity: Relative humidity percentage
- timestamp: Block height when reading was taken
- sensor-id: Monitoring device identifier
- location: GPS coordinates or description
- is-violation: Whether reading exceeded thresholds

### Sensor Registration
- operator: Entity responsible for sensor
- is-certified: Current authorization status
- last-calibrated: Block height of most recent calibration

### Audit Event
- event-type: Classification of event
- shipment-id: Associated shipment reference
- timestamp: Block height when event occurred
- details: Additional event information

## Error Codes

- **100**: Unauthorized access
- **101**: Shipment not found
- **102**: Invalid temperature
- **103**: Shipment already exists
- **104**: Temperature violation
- **105**: Invalid timestamp
- **106**: Shipment completed
- **107**: Invalid threshold
- **108**: Sensor not authorized
- **109**: Invalid status
- **110**: Invalid input
- **111**: Invalid sensor ID
- **112**: Invalid principal
- **113**: Invalid string

## Use Cases

### Pharmaceutical Distribution
Monitor vaccine shipments requiring strict 2-8°C storage, with automatic alerts for any temperature excursions that could compromise efficacy.

### Biological Samples
Track ultra-cold shipments at -80°C for research materials, stem cells, or specialized biologics.

### Food Safety
Ensure perishable food items remain within safe temperature ranges during transportation, providing proof of compliance for regulatory audits.

### Regulatory Compliance
Generate immutable audit trails for FDA, EMA, or other regulatory body inspections, demonstrating proper cold chain maintenance.