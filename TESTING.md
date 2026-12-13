# FocusNFlow Testing Evidence - Marc Chishibanji

## Feature 1: Campus Sign-In (Auth)
**Test 1.1: Authorized Path**
- Action: Enter valid campus email and password.
- Result: User is signed in and routed to the Home shell. (Pass)
![Auth Test](Marcscreenshots/auth_test.png)

**Test 1.2: Unauthorized/Invalid Path**
- Action: Attempt to book a room with an unverified email.
- Result: App blocks action and displays "Please verify your email address". (Pass)
![Booking Block](Marcscreenshots/booking_block.png)

## Feature 2: Room Map & Booking 
**Test 2.1: Real-time Occupancy** 
- Action: View Room Map. 
- Result: Map loads pins. List shows states (STALE, OPEN, unknown). (Pass)
![Map States](Marcscreenshots/map_states.png)

**Test 2.2: Room Booking (Capacity)**
- Action: Click "Book Room" on Library South (6/6 seats).
- Result: App successfully writes booking to Firestore. (Pass)
![Booking Success](Marcscreenshots/booking_success.png)

## Feature 3: Course Group Membership
**Test 3.1: Join Group (Normal)**
- Action: Click "Join" on CSC 4360.
- Result: Member count updates from 1/3 to 2/3. (Pass)
![Group Join](Marcscreenshots/group_join.png)

**Test 3.2: Capacity Race (Boundary)** 
- Action: Add fake users to max out capacity at 3/3. Click Join. 
- Result: Transaction blocks the action and prevents exceeding capacity. (Pass)
![Group Full](Marcscreenshots/group_full.png)

**Test 3.3: Leave Group** 
- Action: Click "Leave Group" in details. 
- Result: Count decreases, seat is freed. (Pass)
![Group Leave](Marcscreenshots/group_leave.png)

## Feature 4: Group Messaging
**Test 4.1: Send and Delete (Soft Delete)**
- Action: Send "Hello". Click trash icon.
- Result: Message appears instantly. Clicking trash changes text to "Message deleted". (Pass)
![Message Delete](Marcscreenshots/message_delete.png)

**Test 4.2: Offline Retry** 
- Action: Turn on airplane mode, send a message, turn off airplane mode. 
- Result: Message queues and sends once reconnected without duplicating. (Pass)
![Offline Retry](Marcscreenshots/offline_retry.png)