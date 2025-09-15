(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-invalid-sensor (err u102))
(define-constant err-already-verified (err u103))
(define-constant err-insufficient-funds (err u104))
(define-constant err-invalid-catch (err u105))

(define-map catches 
  {catch-id: uint} 
  {
    fisher: principal,
    species: (string-ascii 50),
    weight: uint,
    location: (string-ascii 100),
    timestamp: uint,
    verified: bool,
    sustainable: bool,
    bounty-claimed: bool
  })

(define-map sensors 
  {sensor-id: principal} 
  {
    active: bool,
    reputation: uint,
    total-verifications: uint
  })

(define-map fisher-stats 
  {fisher: principal} 
  {
    total-catches: uint,
    sustainable-catches: uint,
    total-bounty: uint
  })

(define-data-var next-catch-id uint u1)
(define-data-var bounty-pool uint u0)
(define-data-var bounty-per-kg uint u100)

(define-public (register-sensor (sensor principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set sensors {sensor-id: sensor} {active: true, reputation: u100, total-verifications: u0})
    (ok true)))

(define-public (deactivate-sensor (sensor principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (match (map-get? sensors {sensor-id: sensor})
      sensor-data (begin
        (map-set sensors {sensor-id: sensor} (merge sensor-data {active: false}))
        (ok true))
      err-not-found)))

(define-public (register-catch (species (string-ascii 50)) (weight uint) (location (string-ascii 100)))
  (let ((catch-id (var-get next-catch-id)))
    (map-set catches 
      {catch-id: catch-id}
      {
        fisher: tx-sender,
        species: species,
        weight: weight,
        location: location,
        timestamp: stacks-block-height,
        verified: false,
        sustainable: false,
        bounty-claimed: false
      })
    (match (map-get? fisher-stats {fisher: tx-sender})
      stats (map-set fisher-stats {fisher: tx-sender} (merge stats {total-catches: (+ (get total-catches stats) u1)}))
      (map-set fisher-stats {fisher: tx-sender} {total-catches: u1, sustainable-catches: u0, total-bounty: u0}))
    (var-set next-catch-id (+ catch-id u1))
    (ok catch-id)))

(define-public (verify-catch (catch-id uint) (is-sustainable bool))
  (let ((sensor-data (unwrap! (map-get? sensors {sensor-id: tx-sender}) err-invalid-sensor)))
    (asserts! (get active sensor-data) err-invalid-sensor)
    (match (map-get? catches {catch-id: catch-id})
      catch-data 
      (begin
        (asserts! (not (get verified catch-data)) err-already-verified)
        (map-set catches {catch-id: catch-id} (merge catch-data {verified: true, sustainable: is-sustainable}))
        (map-set sensors {sensor-id: tx-sender} 
          (merge sensor-data {
            total-verifications: (+ (get total-verifications sensor-data) u1),
            reputation: (if is-sustainable (+ (get reputation sensor-data) u1) (get reputation sensor-data))
          }))
        (ok true))
      err-not-found)))

(define-public (claim-bounty (catch-id uint))
  (match (map-get? catches {catch-id: catch-id})
    catch-data
    (begin
      (asserts! (is-eq (get fisher catch-data) tx-sender) err-owner-only)
      (asserts! (get verified catch-data) err-not-found)
      (asserts! (get sustainable catch-data) err-invalid-catch)
      (asserts! (not (get bounty-claimed catch-data)) err-already-verified)
      (let ((bounty-amount (* (get weight catch-data) (var-get bounty-per-kg))))
        (asserts! (>= (var-get bounty-pool) bounty-amount) err-insufficient-funds)
        (try! (stx-transfer? bounty-amount (as-contract tx-sender) tx-sender))
        (var-set bounty-pool (- (var-get bounty-pool) bounty-amount))
        (map-set catches {catch-id: catch-id} (merge catch-data {bounty-claimed: true}))
        (match (map-get? fisher-stats {fisher: tx-sender})
          stats (map-set fisher-stats {fisher: tx-sender} 
            (merge stats {
              sustainable-catches: (+ (get sustainable-catches stats) u1),
              total-bounty: (+ (get total-bounty stats) bounty-amount)
            }))
          (map-set fisher-stats {fisher: tx-sender} 
            {total-catches: u1, sustainable-catches: u1, total-bounty: bounty-amount}))
        (ok bounty-amount)))
    err-not-found))

(define-public (fund-bounty-pool)
  (let ((amount (stx-get-balance tx-sender)))
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (var-set bounty-pool (+ (var-get bounty-pool) amount))
    (ok amount)))

(define-public (set-bounty-rate (new-rate uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set bounty-per-kg new-rate)
    (ok true)))

(define-public (emergency-withdraw (amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= amount (var-get bounty-pool)) err-insufficient-funds)
    (try! (as-contract (stx-transfer? amount tx-sender contract-owner)))
    (var-set bounty-pool (- (var-get bounty-pool) amount))
    (ok amount)))

(define-read-only (get-catch (catch-id uint))
  (map-get? catches {catch-id: catch-id}))

(define-read-only (get-sensor (sensor principal))
  (map-get? sensors {sensor-id: sensor}))

(define-read-only (get-fisher-stats (fisher principal))
  (map-get? fisher-stats {fisher: fisher}))

(define-read-only (get-bounty-pool)
  (var-get bounty-pool))

(define-read-only (get-bounty-rate)
  (var-get bounty-per-kg))

(define-read-only (get-next-catch-id)
  (var-get next-catch-id))

(define-read-only (calculate-bounty (weight uint))
  (* weight (var-get bounty-per-kg)))

(define-read-only (is-catch-sustainable (catch-id uint))
  (match (map-get? catches {catch-id: catch-id})
    catch-data (and (get verified catch-data) (get sustainable catch-data))
    false))

(define-read-only (get-fisher-sustainability-rate (fisher principal))
  (match (map-get? fisher-stats {fisher: fisher})
    stats 
    (if (> (get total-catches stats) u0)
      (/ (* (get sustainable-catches stats) u100) (get total-catches stats))
      u0)
    u0))
