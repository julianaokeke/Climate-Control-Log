;; Cold Chain Logistics Tracker Smart Contract
;; A blockchain-based system for monitoring and verifying temperature-controlled transportation
;; of sensitive cargo such as pharmaceuticals, vaccines, biologics, and perishable foods.
;; Features include real-time temperature monitoring, automated compliance checking, immutable
;; audit trails, and multi-party authorization controls.

;; Error constants for contract operations
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-SHIPMENT-NOT-FOUND (err u101))
(define-constant ERR-INVALID-TEMPERATURE (err u102))
(define-constant ERR-SHIPMENT-ALREADY-EXISTS (err u103))
(define-constant ERR-TEMPERATURE-VIOLATION (err u104))
(define-constant ERR-INVALID-TIMESTAMP (err u105))
(define-constant ERR-SHIPMENT-COMPLETED (err u106))
(define-constant ERR-INVALID-THRESHOLD (err u107))
(define-constant ERR-SENSOR-NOT-AUTHORIZED (err u108))
(define-constant ERR-INVALID-STATUS (err u109))
(define-constant ERR-INVALID-INPUT (err u110))
(define-constant ERR-INVALID-SENSOR-ID (err u111))
(define-constant ERR-INVALID-PRINCIPAL (err u112))
(define-constant ERR-INVALID-STRING (err u113))

;; Physical and technical constraints for the system
(define-constant min-temperature-celsius -8000) ;; -80.00C for ultra-cold storage
(define-constant max-temperature-celsius 6000)  ;; 60.00C maximum safe limit
(define-constant max-timestamp u4294967295)     ;; Maximum block height value
(define-constant max-humidity-percent u100)     ;; Humidity as percentage (0-100)
(define-constant max-shipment-id u4294967295)   ;; Maximum shipment identifier

;; Contract owner with administrative privileges
(define-constant admin-principal tx-sender)

;; Shipment lifecycle status codes
(define-constant status-created u0)      ;; Shipment initialized but not started
(define-constant status-in-transit u1)   ;; Actively being transported
(define-constant status-delivered u2)    ;; Successfully completed delivery
(define-constant status-compromised u3)  ;; Temperature violations detected

;; Primary shipment data storage with all relevant metadata
(define-map shipments
  { shipment-id: uint }
  {
    shipper: principal,              ;; Party initiating the shipment
    receiver: principal,             ;; Destination party receiving goods
    carrier: principal,              ;; Transport company handling delivery
    cargo-type: (string-ascii 50),  ;; Description of goods being transported
    min-temp: int,                   ;; Lower temperature bound in Celsius * 100
    max-temp: int,                   ;; Upper temperature bound in Celsius * 100
    created-at: uint,                ;; Block height when shipment was created
    status: uint,                    ;; Current lifecycle status code
    violation-count: uint,           ;; Number of temperature threshold breaches
    last-updated: uint               ;; Block height of most recent update
  }
)

;; Temperature and environmental readings from IoT sensors
(define-map sensor-readings
  { shipment-id: uint, reading-id: uint }
  {
    temperature: int,                    ;; Recorded temperature in Celsius * 100
    humidity: uint,                      ;; Relative humidity percentage
    timestamp: uint,                     ;; Block height when reading was taken
    sensor-id: (string-ascii 32),       ;; Unique identifier for monitoring device
    location: (string-ascii 100),       ;; GPS coordinates or location description
    is-violation: bool                   ;; Whether reading exceeded thresholds
  }
)

;; Counter tracking total readings per shipment
(define-map reading-counters
  { shipment-id: uint }
  { count: uint }
)

;; Registry of authorized temperature monitoring sensors
(define-map sensors
  { sensor-id: (string-ascii 32) }
  {
    operator: principal,       ;; Entity responsible for sensor operation
    is-certified: bool,        ;; Whether sensor is currently authorized
    last-calibrated: uint      ;; Block height of most recent calibration
  }
)

;; Auto-incrementing counter for assigning new shipment IDs
(define-data-var next-shipment-id uint u1)

;; Immutable audit log for compliance and tracking purposes
(define-map audit-events
  { event-id: uint }
  {
    event-type: (string-ascii 20),      ;; Classification of event
    shipment-id: uint,                   ;; Associated shipment reference
    timestamp: uint,                     ;; When event occurred
    details: (string-ascii 200)          ;; Additional event information
  }
)

;; Auto-incrementing counter for audit event IDs
(define-data-var next-event-id uint u1)

;; Validates sensor identifier meets format requirements
(define-private (is-valid-sensor-id (id (string-ascii 32)))
  (and 
    (> (len id) u0)
    (<= (len id) u32)
  )
)

;; Validates cargo description string length and content
(define-private (is-valid-cargo-type (description (string-ascii 50)))
  (and 
    (> (len description) u0)
    (<= (len description) u50)
  )
)

;; Validates geographic location string format
(define-private (is-valid-location (coords (string-ascii 100)))
  (and 
    (> (len coords) u0)
    (<= (len coords) u100)
  )
)

;; Prevents use of zero or invalid principal addresses
(define-private (is-valid-principal (address principal))
  (not (is-eq address 'ST000000000000000000002AMW42H))
)

;; Ensures shipment ID is within acceptable bounds
(define-private (is-valid-shipment-id (id uint))
  (and 
    (> id u0)
    (<= id max-shipment-id)
  )
)

;; Verifies humidity reading is physically possible
(define-private (is-valid-humidity (humidity uint))
  (<= humidity max-humidity-percent)
)

;; Registers a new IoT temperature sensor for monitoring shipments
(define-public (add-sensor (id (string-ascii 32)) (operator principal))
  (begin
    ;; Only contract administrator can register sensors
    (asserts! (is-eq tx-sender admin-principal) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-valid-sensor-id id) ERR-INVALID-SENSOR-ID)
    (asserts! (is-valid-principal operator) ERR-INVALID-PRINCIPAL)
    
    ;; Store sensor with certification and calibration timestamp
    (map-set sensors
      { sensor-id: id }
      {
        operator: operator,
        is-certified: true,
        last-calibrated: block-height
      }
    )
    (ok true)
  )
)

;; Creates a new temperature-controlled shipment with compliance parameters
(define-public (create-shipment 
  (receiver principal) 
  (carrier principal) 
  (cargo-type (string-ascii 50))
  (min-temp int)
  (max-temp int))
  (let ((shipment-id (var-get next-shipment-id)))
    
    ;; Validate all input parameters
    (asserts! (is-valid-principal receiver) ERR-INVALID-PRINCIPAL)
    (asserts! (is-valid-principal carrier) ERR-INVALID-PRINCIPAL)
    (asserts! (is-valid-cargo-type cargo-type) ERR-INVALID-STRING)
    (asserts! (and (>= min-temp min-temperature-celsius) 
                   (<= max-temp max-temperature-celsius)) ERR-INVALID-THRESHOLD)
    (asserts! (< min-temp max-temp) ERR-INVALID-THRESHOLD)
    (asserts! (is-none (map-get? shipments { shipment-id: shipment-id })) 
              ERR-SHIPMENT-ALREADY-EXISTS)
    
    ;; Initialize shipment with starting parameters
    (map-set shipments
      { shipment-id: shipment-id }
      {
        shipper: tx-sender,
        receiver: receiver,
        carrier: carrier,
        cargo-type: cargo-type,
        min-temp: min-temp,
        max-temp: max-temp,
        created-at: block-height,
        status: status-created,
        violation-count: u0,
        last-updated: block-height
      }
    )
    
    ;; Initialize reading counter for this shipment
    (map-set reading-counters
      { shipment-id: shipment-id }
      { count: u0 }
    )
    
    ;; Increment shipment ID for next shipment
    (var-set next-shipment-id (+ shipment-id u1))
    
    ;; Log creation event to audit trail
    (unwrap! (log-event "SHIPMENT_CREATED" shipment-id "New shipment initialized") 
             ERR-UNAUTHORIZED-ACCESS)
    (ok shipment-id)
  )
)

;; Records a temperature and humidity reading from an authorized sensor
(define-public (add-reading 
  (shipment-id uint)
  (temperature int)
  (humidity uint)
  (sensor-id (string-ascii 32))
  (location (string-ascii 100)))
  (let (
    ;; Retrieve shipment and sensor information
    (shipment-data (unwrap! (map-get? shipments { shipment-id: shipment-id }) 
                           ERR-SHIPMENT-NOT-FOUND))
    (sensor-data (unwrap! (map-get? sensors { sensor-id: sensor-id }) 
                          ERR-SENSOR-NOT-AUTHORIZED))
    (counter (default-to { count: u0 } 
                         (map-get? reading-counters { shipment-id: shipment-id })))
    (reading-id (get count counter))
    
    ;; Determine if reading violates temperature thresholds
    (is-violation (or (< temperature (get min-temp shipment-data)) 
                      (> temperature (get max-temp shipment-data))))
  )
    ;; Validate all input parameters
    (asserts! (is-valid-shipment-id shipment-id) ERR-INVALID-INPUT)
    (asserts! (is-valid-humidity humidity) ERR-INVALID-INPUT)
    (asserts! (is-valid-sensor-id sensor-id) ERR-INVALID-SENSOR-ID)
    (asserts! (is-valid-location location) ERR-INVALID-STRING)
    (asserts! (get is-certified sensor-data) ERR-SENSOR-NOT-AUTHORIZED)
    (asserts! (and (>= temperature min-temperature-celsius) 
                   (<= temperature max-temperature-celsius)) ERR-INVALID-TEMPERATURE)
    
    ;; Cannot add readings to completed or delivered shipments
    (asserts! (< (get status shipment-data) status-delivered) 
              ERR-SHIPMENT-COMPLETED)
    
    ;; Store the environmental reading
    (map-set sensor-readings
      { shipment-id: shipment-id, reading-id: reading-id }
      {
        temperature: temperature,
        humidity: humidity,
        timestamp: block-height,
        sensor-id: sensor-id,
        location: location,
        is-violation: is-violation
      }
    )
    
    ;; Increment the reading counter
    (map-set reading-counters
      { shipment-id: shipment-id }
      { count: (+ reading-id u1) }
    )
    
    ;; Update shipment with latest information and violation status
    (map-set shipments
      { shipment-id: shipment-id }
      (merge shipment-data {
        last-updated: block-height,
        violation-count: (if is-violation 
          (+ (get violation-count shipment-data) u1)
          (get violation-count shipment-data)
        ),
        status: (if is-violation 
                    status-compromised 
                    (get status shipment-data))
      })
    )
    
    ;; Log violation event if threshold was exceeded
    (if is-violation
      (begin
        (unwrap! (log-event "TEMP_VIOLATION" shipment-id 
          (concat "Temp: " (int-to-string temperature))) ERR-UNAUTHORIZED-ACCESS)
        (ok reading-id)
      )
      (ok reading-id)
    )
  )
)

;; Updates the lifecycle status of a shipment with proper authorization
(define-public (update-status (shipment-id uint) (new-status uint))
  (let ((shipment-data (unwrap! (map-get? shipments { shipment-id: shipment-id }) 
                               ERR-SHIPMENT-NOT-FOUND)))
    
    ;; Validate inputs
    (asserts! (is-valid-shipment-id shipment-id) ERR-INVALID-INPUT)
    
    ;; Only authorized parties can update status
    (asserts! (or 
      (is-eq tx-sender (get shipper shipment-data))
      (is-eq tx-sender (get receiver shipment-data))
      (is-eq tx-sender (get carrier shipment-data))
    ) ERR-UNAUTHORIZED-ACCESS)
    
    ;; Validate status code
    (asserts! (<= new-status status-compromised) ERR-INVALID-STATUS)
    
    ;; Update shipment status and timestamp
    (map-set shipments
      { shipment-id: shipment-id }
      (merge shipment-data { 
        status: new-status,
        last-updated: block-height
      })
    )
    
    ;; Log status change to audit trail
    (unwrap! (log-event "STATUS_UPDATE" shipment-id 
      (concat "New status: " (uint-to-string new-status))) ERR-UNAUTHORIZED-ACCESS)
    (ok true)
  )
)

;; Retrieves complete information about a specific shipment
(define-read-only (get-shipment (shipment-id uint))
  (map-get? shipments { shipment-id: shipment-id })
)

;; Retrieves a specific temperature reading for a shipment
(define-read-only (get-reading (shipment-id uint) (reading-id uint))
  (map-get? sensor-readings { shipment-id: shipment-id, reading-id: reading-id })
)

;; Checks if a shipment has experienced any temperature violations
(define-read-only (has-violations (shipment-id uint))
  (match (map-get? shipments { shipment-id: shipment-id })
    data (ok (> (get violation-count data) u0))
    ERR-SHIPMENT-NOT-FOUND
  )
)

;; Returns the total number of readings recorded for a shipment
(define-read-only (get-reading-count (shipment-id uint))
  (match (map-get? reading-counters { shipment-id: shipment-id })
    counter (ok (get count counter))
    (ok u0)
  )
)

;; Checks if a sensor is currently certified for use
(define-read-only (is-sensor-certified (sensor-id (string-ascii 32)))
  (match (map-get? sensors { sensor-id: sensor-id })
    data (ok (get is-certified data))
    (ok false)
  )
)

;; Calculates the percentage of readings that were within acceptable thresholds
(define-read-only (get-compliance-rate (shipment-id uint))
  (let (
    (shipment-data (unwrap! (map-get? shipments { shipment-id: shipment-id }) 
                            ERR-SHIPMENT-NOT-FOUND))
    (total-readings (unwrap-panic (get-reading-count shipment-id)))
    (violations (get violation-count shipment-data))
  )
    ;; Return 100% if no readings yet, otherwise calculate percentage
    (if (is-eq total-readings u0)
      (ok u100)
      (ok (/ (* (- total-readings violations) u100) total-readings))
    )
  )
)

;; Records an event to the immutable audit trail
(define-private (log-event (event-type (string-ascii 20)) (shipment-id uint) (details (string-ascii 200)))
  (let ((event-id (var-get next-event-id)))
    (map-set audit-events
      { event-id: event-id }
      {
        event-type: event-type,
        shipment-id: shipment-id,
        timestamp: block-height,
        details: details
      }
    )
    (var-set next-event-id (+ event-id u1))
    (ok event-id)
  )
)

;; Converts unsigned integer to ASCII string for logging
(define-read-only (uint-to-string (value uint))
  (if (is-eq value u0) "0"
    (if (is-eq value u1) "1"
      (if (is-eq value u2) "2"
        (if (is-eq value u3) "3"
          (if (is-eq value u4) "4"
            (if (is-eq value u5) "5"
              (if (is-eq value u6) "6"
                (if (is-eq value u7) "7"
                  (if (is-eq value u8) "8"
                    (if (is-eq value u9) "9"
                      "N"
                    )
                  )
                )
              )
            )
          )
        )
      )
    )
  )
)

;; Converts signed integer to ASCII string including negative values
(define-read-only (int-to-string (value int))
  (if (>= value 0)
    (uint-to-string (to-uint value))
    (concat "-" (uint-to-string (to-uint (* value -1))))
  )
)

;; Revokes certification for a compromised or malfunctioning sensor
(define-public (revoke-sensor (sensor-id (string-ascii 32)))
  (begin
    ;; Only administrator can revoke sensor certification
    (asserts! (is-eq tx-sender admin-principal) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-valid-sensor-id sensor-id) ERR-INVALID-SENSOR-ID)
    
    ;; Update sensor certification status to false
    (match (map-get? sensors { sensor-id: sensor-id })
      data (begin
        (map-set sensors
          { sensor-id: sensor-id }
          (merge data { is-certified: false })
        )
        (ok true)
      )
      ERR-SENSOR-NOT-AUTHORIZED
    )
  )
)

;; Retrieves a specific audit event by its ID
(define-read-only (get-audit-event (event-id uint))
  (map-get? audit-events { event-id: event-id })
)