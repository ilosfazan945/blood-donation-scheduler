;; Blood Donation Appointment Scheduler
;; A token-powered system for scheduling blood donations and rewarding consistent donors

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-input (err u104))
(define-constant err-slot-full (err u105))
(define-constant err-slot-unavailable (err u106))
(define-constant err-already-booked (err u107))
(define-constant err-insufficient-balance (err u108))
(define-constant err-invalid-time (err u109))
(define-constant err-not-hospital (err u110))
(define-constant err-already-checked-in (err u111))
(define-constant err-not-booked (err u112))
(define-constant err-too-late-to-cancel (err u113))

;; Token reward constants
(define-constant base-donation-reward u100)
(define-constant first-time-bonus u50)
(define-constant punctuality-bonus-percent u20)
(define-constant consistency-bonus-percent u50)
(define-constant consistency-threshold u5)
(define-constant cancellation-penalty u25)
(define-constant no-show-penalty u50)
(define-constant cancellation-grace-period u86400) ;; 24 hours in seconds

;; Data Variables
(define-data-var next-appointment-id uint u1)
(define-data-var total-donations-completed uint u0)
(define-data-var total-tokens-distributed uint u0)
(define-data-var base-reward-rate uint u100)

;; Data Maps

;; Donor information
(define-map donors
    principal
    {
        registered: bool,
        total-donations: uint,
        total-appointments: uint,
        cancellations: uint,
        no-shows: uint,
        token-balance: uint,
        pending-rewards: uint,
        reliability-score: uint,
        registration-time: uint
    }
)

;; Hospital/donation center information
(define-map hospitals
    principal
    {
        registered: bool,
        name: (string-ascii 50),
        total-donations-processed: uint,
        registration-time: uint,
        active: bool
    }
)

;; Appointment slot details
(define-map appointment-slots
    uint
    {
        hospital: principal,
        scheduled-time: uint,
        capacity: uint,
        current-bookings: uint,
        reward-amount: uint,
        status: (string-ascii 20),
        created-time: uint
    }
)

;; Appointment bookings
(define-map bookings
    { slot-id: uint, donor: principal }
    {
        booked: bool,
        booking-time: uint,
        checked-in: bool,
        check-in-time: uint,
        completed: bool,
        completion-time: uint,
        cancelled: bool,
        cancellation-time: uint
    }
)

;; Track donor's active appointment
(define-map donor-active-appointment
    principal
    uint
)

;; Track slot bookings by donor
(define-map slot-donors
    { slot-id: uint, index: uint }
    principal
)

;; Read-only functions

(define-read-only (get-donor-info (donor principal))
    (ok (map-get? donors donor))
)

(define-read-only (get-hospital-info (hospital principal))
    (ok (map-get? hospitals hospital))
)

(define-read-only (get-appointment-slot (slot-id uint))
    (ok (map-get? appointment-slots slot-id))
)

(define-read-only (get-booking-info (slot-id uint) (donor principal))
    (ok (map-get? bookings { slot-id: slot-id, donor: donor }))
)

(define-read-only (get-donor-active-appointment (donor principal))
    (ok (map-get? donor-active-appointment donor))
)

(define-read-only (get-contract-stats)
    (ok {
        total-donations: (var-get total-donations-completed),
        total-tokens: (var-get total-tokens-distributed),
        next-slot-id: (var-get next-appointment-id),
        base-reward: (var-get base-reward-rate)
    })
)

(define-read-only (calculate-donor-reward (donor principal) (on-time bool))
    (let
        (
            (donor-data (unwrap! (map-get? donors donor) (err u0)))
            (base-reward (var-get base-reward-rate))
            (total-donations (get total-donations donor-data))
            (reliability (get reliability-score donor-data))
        )
        (let
            (
                (first-time-amount (if (is-eq total-donations u0) first-time-bonus u0))
                (consistency-bonus (if (>= total-donations consistency-threshold)
                    (/ (* base-reward consistency-bonus-percent) u100)
                    u0
                ))
                (punctuality-bonus (if on-time
                    (/ (* base-reward punctuality-bonus-percent) u100)
                    u0
                ))
            )
            (ok (+ base-reward first-time-amount consistency-bonus punctuality-bonus))
        )
    )
)

(define-read-only (is-donor-registered (donor principal))
    (match (map-get? donors donor)
        donor-data (ok (get registered donor-data))
        (ok false)
    )
)

(define-read-only (is-hospital-registered (hospital principal))
    (match (map-get? hospitals hospital)
        hospital-data (ok (get registered hospital-data))
        (ok false)
    )
)

;; Public functions

;; Donor registration
(define-public (register-donor)
    (let
        (
            (donor tx-sender)
        )
        (asserts! (is-none (map-get? donors donor)) err-already-exists)
        (map-set donors donor {
            registered: true,
            total-donations: u0,
            total-appointments: u0,
            cancellations: u0,
            no-shows: u0,
            token-balance: u0,
            pending-rewards: u0,
            reliability-score: u100,
            registration-time: stacks-block-height
        })
        (ok true)
    )
)

;; Hospital registration
(define-public (register-hospital (name (string-ascii 50)))
    (let
        (
            (hospital tx-sender)
        )
        (asserts! (is-none (map-get? hospitals hospital)) err-already-exists)
        (map-set hospitals hospital {
            registered: true,
            name: name,
            total-donations-processed: u0,
            registration-time: stacks-block-height,
            active: true
        })
        (ok true)
    )
)

;; Create appointment slot (hospital only)
(define-public (create-appointment-slot (scheduled-time uint) (capacity uint) (reward-amount uint))
    (let
        (
            (hospital tx-sender)
            (slot-id (var-get next-appointment-id))
            (hospital-data (unwrap! (map-get? hospitals hospital) err-not-hospital))
        )
        (asserts! (get registered hospital-data) err-not-hospital)
        (asserts! (get active hospital-data) err-unauthorized)
        (asserts! (> capacity u0) err-invalid-input)
        (asserts! (> scheduled-time stacks-block-height) err-invalid-time)
        
        (map-set appointment-slots slot-id {
            hospital: hospital,
            scheduled-time: scheduled-time,
            capacity: capacity,
            current-bookings: u0,
            reward-amount: reward-amount,
            status: "active",
            created-time: stacks-block-height
        })
        
        (var-set next-appointment-id (+ slot-id u1))
        (ok slot-id)
    )
)

;; Book appointment
(define-public (book-appointment (slot-id uint))
    (let
        (
            (donor tx-sender)
            (donor-data (unwrap! (map-get? donors donor) err-not-found))
            (slot-data (unwrap! (map-get? appointment-slots slot-id) err-not-found))
            (active-appointment (map-get? donor-active-appointment donor))
        )
        (asserts! (get registered donor-data) err-unauthorized)
        (asserts! (is-none active-appointment) err-already-booked)
        (asserts! (is-eq (get status slot-data) "active") err-slot-unavailable)
        (asserts! (< (get current-bookings slot-data) (get capacity slot-data)) err-slot-full)
        (asserts! (> (get scheduled-time slot-data) stacks-block-height) err-invalid-time)
        
        ;; Create booking
        (map-set bookings { slot-id: slot-id, donor: donor } {
            booked: true,
            booking-time: stacks-block-height,
            checked-in: false,
            check-in-time: u0,
            completed: false,
            completion-time: u0,
            cancelled: false,
            cancellation-time: u0
        })
        
        ;; Update slot bookings
        (map-set appointment-slots slot-id
            (merge slot-data { current-bookings: (+ (get current-bookings slot-data) u1) })
        )
        
        ;; Update donor stats
        (map-set donors donor
            (merge donor-data { total-appointments: (+ (get total-appointments donor-data) u1) })
        )
        
        ;; Set active appointment
        (map-set donor-active-appointment donor slot-id)
        
        (ok true)
    )
)

;; Cancel appointment
(define-public (cancel-appointment (slot-id uint))
    (let
        (
            (donor tx-sender)
            (donor-data (unwrap! (map-get? donors donor) err-not-found))
            (slot-data (unwrap! (map-get? appointment-slots slot-id) err-not-found))
            (booking-data (unwrap! (map-get? bookings { slot-id: slot-id, donor: donor }) err-not-booked))
            (time-until-appointment (- (get scheduled-time slot-data) stacks-block-height))
        )
        (asserts! (get booked booking-data) err-not-booked)
        (asserts! (not (get cancelled booking-data)) err-not-booked)
        (asserts! (not (get completed booking-data)) err-not-booked)
        
        ;; Apply penalty if cancelling within grace period
        (let
            (
                (penalty (if (< time-until-appointment cancellation-grace-period)
                    cancellation-penalty
                    u0
                ))
                (new-balance (if (>= (get token-balance donor-data) penalty)
                    (- (get token-balance donor-data) penalty)
                    u0
                ))
            )
            
            ;; Update booking
            (map-set bookings { slot-id: slot-id, donor: donor }
                (merge booking-data {
                    cancelled: true,
                    cancellation-time: stacks-block-height
                })
            )
            
            ;; Update slot
            (map-set appointment-slots slot-id
                (merge slot-data { current-bookings: (- (get current-bookings slot-data) u1) })
            )
            
            ;; Update donor
            (map-set donors donor
                (merge donor-data {
                    cancellations: (+ (get cancellations donor-data) u1),
                    token-balance: new-balance,
                    reliability-score: (if (> (get reliability-score donor-data) u5)
                        (- (get reliability-score donor-data) u5)
                        u0
                    )
                })
            )
            
            ;; Remove active appointment
            (map-delete donor-active-appointment donor)
            
            (ok true)
        )
    )
)

;; Check in donor (hospital only)
(define-public (check-in-donor (slot-id uint) (donor principal))
    (let
        (
            (hospital tx-sender)
            (hospital-data (unwrap! (map-get? hospitals hospital) err-not-hospital))
            (slot-data (unwrap! (map-get? appointment-slots slot-id) err-not-found))
            (booking-data (unwrap! (map-get? bookings { slot-id: slot-id, donor: donor }) err-not-booked))
        )
        (asserts! (is-eq (get hospital slot-data) hospital) err-unauthorized)
        (asserts! (get booked booking-data) err-not-booked)
        (asserts! (not (get checked-in booking-data)) err-already-checked-in)
        (asserts! (not (get cancelled booking-data)) err-not-booked)
        
        (map-set bookings { slot-id: slot-id, donor: donor }
            (merge booking-data {
                checked-in: true,
                check-in-time: stacks-block-height
            })
        )
        
        (ok true)
    )
)

;; Complete donation (hospital only)
(define-public (complete-donation (slot-id uint) (donor-principal principal))
    (let
        (
            (hospital tx-sender)
            (hospital-data (unwrap! (map-get? hospitals hospital) err-not-hospital))
            (slot-data (unwrap! (map-get? appointment-slots slot-id) err-not-found))
            (booking-data (unwrap! (map-get? bookings { slot-id: slot-id, donor: donor-principal }) err-not-booked))
            (donor-data (unwrap! (map-get? donors donor-principal) err-not-found))
        )
        (asserts! (is-eq (get hospital slot-data) hospital) err-unauthorized)
        (asserts! (get checked-in booking-data) err-not-booked)
        (asserts! (not (get completed booking-data)) err-already-checked-in)
        
        (let
            (
                (on-time (>= (get scheduled-time slot-data) (get check-in-time booking-data)))
                (reward (unwrap! (calculate-donor-reward donor-principal on-time) err-invalid-input))
            )
            
            ;; Update booking
            (map-set bookings { slot-id: slot-id, donor: donor-principal }
                (merge booking-data {
                    completed: true,
                    completion-time: stacks-block-height
                })
            )
            
            ;; Update donor
            (map-set donors donor-principal
                (merge donor-data {
                    total-donations: (+ (get total-donations donor-data) u1),
                    pending-rewards: (+ (get pending-rewards donor-data) reward),
                    reliability-score: (if (< (get reliability-score donor-data) u100)
                        (+ (get reliability-score donor-data) u2)
                        u100
                    )
                })
            )
            
            ;; Update hospital
            (map-set hospitals hospital
                (merge hospital-data {
                    total-donations-processed: (+ (get total-donations-processed hospital-data) u1)
                })
            )
            
            ;; Update contract stats
            (var-set total-donations-completed (+ (var-get total-donations-completed) u1))
            (var-set total-tokens-distributed (+ (var-get total-tokens-distributed) reward))
            
            ;; Remove active appointment
            (map-delete donor-active-appointment donor-principal)
            
            (ok reward)
        )
    )
)

;; Claim rewards
(define-public (claim-rewards)
    (let
        (
            (donor tx-sender)
            (donor-data (unwrap! (map-get? donors donor) err-not-found))
            (pending (get pending-rewards donor-data))
        )
        (asserts! (> pending u0) err-insufficient-balance)
        
        (map-set donors donor
            (merge donor-data {
                token-balance: (+ (get token-balance donor-data) pending),
                pending-rewards: u0
            })
        )
        
        (ok pending)
    )
)

;; Record no-show (hospital only)
(define-public (record-no-show (slot-id uint) (donor-principal principal))
    (let
        (
            (hospital tx-sender)
            (hospital-data (unwrap! (map-get? hospitals hospital) err-not-hospital))
            (slot-data (unwrap! (map-get? appointment-slots slot-id) err-not-found))
            (booking-data (unwrap! (map-get? bookings { slot-id: slot-id, donor: donor-principal }) err-not-booked))
            (donor-data (unwrap! (map-get? donors donor-principal) err-not-found))
        )
        (asserts! (is-eq (get hospital slot-data) hospital) err-unauthorized)
        (asserts! (get booked booking-data) err-not-booked)
        (asserts! (not (get checked-in booking-data)) err-already-checked-in)
        (asserts! (>= stacks-block-height (get scheduled-time slot-data)) err-invalid-time)
        
        (let
            (
                (new-balance (if (>= (get token-balance donor-data) no-show-penalty)
                    (- (get token-balance donor-data) no-show-penalty)
                    u0
                ))
            )
            
            ;; Update booking
            (map-set bookings { slot-id: slot-id, donor: donor-principal }
                (merge booking-data {
                    cancelled: true,
                    cancellation-time: stacks-block-height
                })
            )
            
            ;; Update donor with penalty
            (map-set donors donor-principal
                (merge donor-data {
                    no-shows: (+ (get no-shows donor-data) u1),
                    token-balance: new-balance,
                    reliability-score: (if (> (get reliability-score donor-data) u10)
                        (- (get reliability-score donor-data) u10)
                        u0
                    )
                })
            )
            
            ;; Remove active appointment
            (map-delete donor-active-appointment donor-principal)
            
            (ok true)
        )
    )
)

;; Update reward rate (owner only)
(define-public (update-base-reward-rate (new-rate uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (> new-rate u0) err-invalid-input)
        (var-set base-reward-rate new-rate)
        (ok true)
    )
)

;; Cancel slot (hospital only)
(define-public (cancel-slot (slot-id uint))
    (let
        (
            (hospital tx-sender)
            (hospital-data (unwrap! (map-get? hospitals hospital) err-not-hospital))
            (slot-data (unwrap! (map-get? appointment-slots slot-id) err-not-found))
        )
        (asserts! (is-eq (get hospital slot-data) hospital) err-unauthorized)
        (asserts! (is-eq (get status slot-data) "active") err-slot-unavailable)
        
        (map-set appointment-slots slot-id
            (merge slot-data { status: "cancelled" })
        )
        
        (ok true)
    )
)

;; title: blood-donation-scheduler
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

