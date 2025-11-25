;; Typewriter Repair Coordinator
;; A smart contract for cataloging spare parts, documenting repair techniques, 
;; and preserving the history of antique typewriter restoration

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-input (err u103))
(define-constant err-unauthorized (err u104))
(define-constant err-insufficient-quantity (err u105))

;; Data Variables
(define-data-var part-id-nonce uint u0)
(define-data-var machine-id-nonce uint u0)
(define-data-var repair-id-nonce uint u0)
(define-data-var restoration-id-nonce uint u0)

;; Data Maps

;; Parts Catalog - stores information about replacement parts
(define-map parts-catalog
  { part-id: uint }
  {
    part-name: (string-ascii 100),
    part-model: (string-ascii 100),
    condition: (string-ascii 50),
    supplier: (string-ascii 100),
    quantity-available: uint,
    unit-cost: uint,
    cataloger: principal,
    date-added: uint
  }
)

;; Typewriter Machines Registry
(define-map machines-registry
  { machine-id: uint }
  {
    machine-model: (string-ascii 100),
    manufacturer: (string-ascii 100),
    year-manufactured: uint,
    serial-number: (string-ascii 50),
    condition: (string-ascii 50),
    owner: principal,
    registration-date: uint
  }
)

;; Repair Records - documents repair procedures
(define-map repair-records
  { repair-id: uint }
  {
    machine-id: uint,
    repair-type: (string-ascii 100),
    repair-description: (string-ascii 500),
    parts-used: (list 10 uint),
    technician: principal,
    repair-date: uint,
    cost: uint,
    status: (string-ascii 20)
  }
)

;; Restoration Projects - tracks ongoing restoration work
(define-map restoration-projects
  { restoration-id: uint }
  {
    machine-id: uint,
    restoration-stage: (string-ascii 100),
    completion-percentage: uint,
    start-date: uint,
    estimated-completion: uint,
    restorer: principal,
    notes: (string-ascii 500)
  }
)

;; Part Usage History - tracks part consumption
(define-map part-usage-history
  { usage-id: uint }
  {
    part-id: uint,
    repair-id: uint,
    quantity-used: uint,
    usage-date: uint
  }
)

;; Machine Restoration History
(define-map machine-restoration-history
  { machine-id: uint, restoration-id: uint }
  { completed: bool }
)

;; Helper Maps for lookups
(define-map part-name-to-id
  { part-name: (string-ascii 100) }
  { part-id: uint }
)

(define-map machine-serial-to-id
  { serial-number: (string-ascii 50) }
  { machine-id: uint }
)

;; Read-Only Functions

(define-read-only (get-part-details (part-id uint))
  (map-get? parts-catalog { part-id: part-id })
)

(define-read-only (get-machine-details (machine-id uint))
  (map-get? machines-registry { machine-id: machine-id })
)

(define-read-only (get-repair-record (repair-id uint))
  (map-get? repair-records { repair-id: repair-id })
)

(define-read-only (get-restoration-project (restoration-id uint))
  (map-get? restoration-projects { restoration-id: restoration-id })
)

(define-read-only (get-part-id-by-name (part-name (string-ascii 100)))
  (map-get? part-name-to-id { part-name: part-name })
)

(define-read-only (get-machine-id-by-serial (serial-number (string-ascii 50)))
  (map-get? machine-serial-to-id { serial-number: serial-number })
)

(define-read-only (get-current-part-nonce)
  (ok (var-get part-id-nonce))
)

(define-read-only (get-current-machine-nonce)
  (ok (var-get machine-id-nonce))
)

(define-read-only (get-current-repair-nonce)
  (ok (var-get repair-id-nonce))
)

(define-read-only (get-current-restoration-nonce)
  (ok (var-get restoration-id-nonce))
)

;; Public Functions

;; Register a new replacement part in the catalog
(define-public (register-part 
  (part-name (string-ascii 100))
  (part-model (string-ascii 100))
  (condition (string-ascii 50))
  (supplier (string-ascii 100))
  (quantity uint)
  (unit-cost uint))
  (let
    (
      (new-part-id (+ (var-get part-id-nonce) u1))
    )
    ;; Validate inputs
    (asserts! (> (len part-name) u0) err-invalid-input)
    (asserts! (> quantity u0) err-invalid-input)
    
    ;; Store part details
    (map-set parts-catalog
      { part-id: new-part-id }
      {
        part-name: part-name,
        part-model: part-model,
        condition: condition,
        supplier: supplier,
        quantity-available: quantity,
        unit-cost: unit-cost,
        cataloger: tx-sender,
        date-added: block-height
      }
    )
    
    ;; Store part name lookup
    (map-set part-name-to-id
      { part-name: part-name }
      { part-id: new-part-id }
    )
    
    ;; Increment nonce
    (var-set part-id-nonce new-part-id)
    (ok new-part-id)
  )
)

;; Register a typewriter machine
(define-public (register-machine
  (machine-model (string-ascii 100))
  (manufacturer (string-ascii 100))
  (year-manufactured uint)
  (serial-number (string-ascii 50))
  (condition (string-ascii 50)))
  (let
    (
      (new-machine-id (+ (var-get machine-id-nonce) u1))
    )
    ;; Validate inputs
    (asserts! (> (len machine-model) u0) err-invalid-input)
    (asserts! (> (len serial-number) u0) err-invalid-input)
    (asserts! (is-none (map-get? machine-serial-to-id { serial-number: serial-number })) err-already-exists)
    
    ;; Store machine details
    (map-set machines-registry
      { machine-id: new-machine-id }
      {
        machine-model: machine-model,
        manufacturer: manufacturer,
        year-manufactured: year-manufactured,
        serial-number: serial-number,
        condition: condition,
        owner: tx-sender,
        registration-date: block-height
      }
    )
    
    ;; Store serial number lookup
    (map-set machine-serial-to-id
      { serial-number: serial-number }
      { machine-id: new-machine-id }
    )
    
    ;; Increment nonce
    (var-set machine-id-nonce new-machine-id)
    (ok new-machine-id)
  )
)

;; Document a repair procedure
(define-public (document-repair
  (machine-id uint)
  (repair-type (string-ascii 100))
  (repair-description (string-ascii 500))
  (parts-used (list 10 uint))
  (cost uint))
  (let
    (
      (new-repair-id (+ (var-get repair-id-nonce) u1))
      (machine-data (unwrap! (map-get? machines-registry { machine-id: machine-id }) err-not-found))
    )
    ;; Validate inputs
    (asserts! (> (len repair-type) u0) err-invalid-input)
    
    ;; Store repair record
    (map-set repair-records
      { repair-id: new-repair-id }
      {
        machine-id: machine-id,
        repair-type: repair-type,
        repair-description: repair-description,
        parts-used: parts-used,
        technician: tx-sender,
        repair-date: block-height,
        cost: cost,
        status: "completed"
      }
    )
    
    ;; Increment nonce
    (var-set repair-id-nonce new-repair-id)
    (ok new-repair-id)
  )
)

;; Create a restoration project
(define-public (create-restoration-project
  (machine-id uint)
  (restoration-stage (string-ascii 100))
  (completion-percentage uint)
  (estimated-completion uint)
  (notes (string-ascii 500)))
  (let
    (
      (new-restoration-id (+ (var-get restoration-id-nonce) u1))
      (machine-data (unwrap! (map-get? machines-registry { machine-id: machine-id }) err-not-found))
    )
    ;; Validate inputs
    (asserts! (<= completion-percentage u100) err-invalid-input)
    (asserts! (> (len restoration-stage) u0) err-invalid-input)
    
    ;; Store restoration project
    (map-set restoration-projects
      { restoration-id: new-restoration-id }
      {
        machine-id: machine-id,
        restoration-stage: restoration-stage,
        completion-percentage: completion-percentage,
        start-date: block-height,
        estimated-completion: estimated-completion,
        restorer: tx-sender,
        notes: notes
      }
    )
    
    ;; Link restoration to machine
    (map-set machine-restoration-history
      { machine-id: machine-id, restoration-id: new-restoration-id }
      { completed: false }
    )
    
    ;; Increment nonce
    (var-set restoration-id-nonce new-restoration-id)
    (ok new-restoration-id)
  )
)

;; Update restoration progress
(define-public (update-restoration-progress
  (restoration-id uint)
  (new-stage (string-ascii 100))
  (new-completion-percentage uint))
  (let
    (
      (restoration-data (unwrap! (map-get? restoration-projects { restoration-id: restoration-id }) err-not-found))
    )
    ;; Verify restorer
    (asserts! (is-eq tx-sender (get restorer restoration-data)) err-unauthorized)
    ;; Validate percentage
    (asserts! (<= new-completion-percentage u100) err-invalid-input)
    
    ;; Update restoration project
    (map-set restoration-projects
      { restoration-id: restoration-id }
      (merge restoration-data {
        restoration-stage: new-stage,
        completion-percentage: new-completion-percentage
      })
    )
    
    ;; Mark as completed if 100%
    (if (is-eq new-completion-percentage u100)
      (map-set machine-restoration-history
        { machine-id: (get machine-id restoration-data), restoration-id: restoration-id }
        { completed: true }
      )
      true
    )
    
    (ok true)
  )
)

;; Update part inventory
(define-public (update-part-inventory
  (part-id uint)
  (quantity-change int))
  (let
    (
      (part-data (unwrap! (map-get? parts-catalog { part-id: part-id }) err-not-found))
      (current-quantity (get quantity-available part-data))
      (new-quantity (if (>= quantity-change 0)
                      (+ current-quantity (to-uint quantity-change))
                      (if (>= current-quantity (to-uint (* quantity-change -1)))
                        (- current-quantity (to-uint (* quantity-change -1)))
                        u0)))
    )
    ;; Update inventory
    (map-set parts-catalog
      { part-id: part-id }
      (merge part-data { quantity-available: new-quantity })
    )
    
    (ok new-quantity)
  )
)

;; Transfer machine ownership
(define-public (transfer-machine-ownership
  (machine-id uint)
  (new-owner principal))
  (let
    (
      (machine-data (unwrap! (map-get? machines-registry { machine-id: machine-id }) err-not-found))
    )
    ;; Verify current owner
    (asserts! (is-eq tx-sender (get owner machine-data)) err-unauthorized)
    
    ;; Update ownership
    (map-set machines-registry
      { machine-id: machine-id }
      (merge machine-data { owner: new-owner })
    )
    
    (ok true)
  )
)
