\# FocusNFlow Testing Evidence



Feature 1: Campus Sign-In (Marc)

&#x20;Test 1.1: Authorized Path

\- Action: Enter valid campus email and password.

\- Result: User is signed in and routed to the Home shell. (Pass)



&#x20;Test 1.2: Unauthorized/Invalid Path

\- Action: Enter unverified email.

\- Result: App blocks sign-in and displays "Verify your campus email". (Pass)



Feature 2: Room Map \& Filters (Marc)

&#x20;Test 2.1: Real-time Occupancy

\- Action: View Room Map. 

\- Result: Map loads pins. List shows capacity (e.g., 3/8), amenities, and states (STALE, OPEN, unknown). (Pass)



&#x20;Test 2.2: Capacity Filter

\- Action: Select "Cap ≥ 6".

\- Result: Rooms with capacity 4 or less disappear from the map and list. (Pass)



Feature 3: Course Group Membership (Marc)

&#x20;Test 3.1: Join Group

\- Action: Click "Join" on CSC 4360.

\- Result: Member count updates from 1/3 to 2/3. (Pass)



&#x20;Test 3.2: Capacity Race (Boundary)

\- Action: Add fake users to max out capacity at 3/3. Click Join.

\- Result: App blocks the action and displays "Group is full". (Pass)



Feature 4: Group Messaging (Marc)

&#x20;Test 4.1: Send and Delete

\- Action: Type "Hello" and send. Click trash icon.

\- Result: Message appears instantly. Clicking trash changes text to "Message deleted" without removing the doc. (Pass)



Test 4.2: Offline Retry

\- Action: Turn on airplane mode, send a message, turn off airplane mode.

\- Result: Message queues and sends once reconnected without duplicating. (Pass)

