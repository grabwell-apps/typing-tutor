import Foundation

/// Original graded reading passages: six levels of three passages, in English, Spanish, French and
/// Brazilian Portuguese.
enum ReadingContent {
    static let english: [[ReadingPassage]] = [
        // Level 1
        [
            ReadingPassage(title: "Morning at home", body: """
            The sun comes in through the window. My cat sleeps on the warm rug. I make toast and a cup of \
            tea. My brother looks for his blue shoes. Mom reads the news at the table. Dad waters the plants \
            by the door. The kitchen smells of bread and butter. We eat, we talk, and then we go.
            """),
            ReadingPassage(title: "A small market", body: """
            On Saturday we walk to the market. The stalls are full of fruit. Red apples sit next to green \
            pears. A man sells fresh fish on ice. A woman has jars of honey and jam. I pick six round \
            oranges. My dad buys eggs and a big cheese. We carry the bags home together.
            """),
            ReadingPassage(title: "A rainy day", body: """
            Dark clouds fill the sky this morning. Then the rain starts to fall. It taps on the roof and the \
            glass. The street is wet and shiny. People hold up their umbrellas. A dog runs under a tree. I \
            put on my boots and coat. I jump in puddles on the way. Soon the sun comes back.
            """),
        ],
        // Level 2
        [
            ReadingPassage(title: "The new puppy", body: """
            Our new puppy came home last week. She is small and brown, with one white ear. We call her \
            Pepper. She likes to chew socks and run after balls. At night she sleeps in a basket by my bed. \
            Sometimes she cries a little, so I sing to her. Is she hungry? Is she cold? My mom says she just \
            misses her family. I think she's happy with us now. She wags her tail when I come home.
            """),
            ReadingPassage(title: "At the library", body: """
            The library is a quiet place near the park. I go there every Tuesday after school. The tall \
            shelves hold books about everything. There are books on ships, stars, and old castles. Today I \
            want a story about the sea. Where can I find one? I ask the man at the front desk. He smiles and \
            shows me the right shelf. I take two books home in my bag. They're due back in two weeks, so \
            I'll read fast.
            """),
            ReadingPassage(title: "A picnic in the park", body: """
            It's a warm day, so we go to the park for a picnic. We find a spot under a big oak tree. My \
            sister spreads out the old red blanket. We have sandwiches, grapes, and cold lemonade. Ducks \
            swim on the pond and wait for crumbs. Can we feed them? Dad says only a little. Later we play \
            catch on the grass. When the sun goes down, we pack up and walk home. What a good day it's been.
            """),
        ],
        // Level 3
        [
            ReadingPassage(title: "How bread is made", body: """
            Bread begins with a few simple things, such as flour, water, salt, and yeast. The baker mixes \
            them in a large bowl until they form a soft dough. Then comes the hard part, which is kneading. \
            The baker pushes, folds, and turns the dough for several minutes until it feels smooth and \
            stretchy. Next, the dough rests in a warm place. The yeast slowly makes tiny bubbles of gas, and \
            the dough grows bigger. After that, the baker shapes it into loaves and puts them in a hot oven. \
            Soon the whole kitchen smells wonderful. When the crust is golden and the loaf sounds hollow, \
            the bread is ready.
            """),
            ReadingPassage(title: "A walk by the sea", body: """
            Early in the morning, the beach is almost empty. The tide has gone out, leaving wet sand that \
            shines like glass. Small birds run along the edge of the water, stopping to poke at the sand \
            with their thin beaks. I walk slowly and look for shells. Some are white and smooth, while \
            others have pink lines or tiny holes. Out past the waves, a fishing boat moves along the coast. \
            The wind smells of salt and seaweed. When I turn around, my footprints stretch behind me in a \
            long, crooked line. By the time I reach the rocks, the water has already started to come back \
            in.
            """),
            ReadingPassage(title: "Busy bees", body: """
            On a sunny afternoon, the garden is full of bees. They move from flower to flower, never staying \
            long in one place. Each bee is looking for nectar, a sweet liquid hidden deep inside the \
            blossom. As it feeds, yellow pollen sticks to its fuzzy body. When the bee visits the next \
            flower, some of that pollen rubs off. This helps the plants make seeds and fruit. Back at the \
            hive, the bees turn nectar into honey and store it in neat wax cells. Thousands of bees can live \
            in one hive, and each has a job to do. Without them, many of our favorite foods would be harder \
            to grow.
            """),
        ],
        // Level 4
        [
            ReadingPassage(title: "The old lighthouse", body: """
            At the end of the rocky point stands a white lighthouse with a red roof. For many years, a \
            keeper lived there with his family. Every evening he climbed the 112 steps to the top and lit \
            the great lamp. Its beam swept across the dark water, warning ships away from the rocks. My \
            grandfather knew the last keeper well. "He never missed a single night," Grandpa told me. "Not \
            in storms, not in fog, not even when he was sick." Today the light works on its own, and no one \
            lives in the little house below. Visitors can still climb the stairs in summer. When I reached \
            the top, I was out of breath, but the view was worth it. I could see the whole bay, and far \
            away, a ship was heading for the harbor.
            """),
            ReadingPassage(title: "Cooking with Grandma", body: """
            Every Sunday, I help my grandmother make soup. She never uses a recipe, but she always knows \
            exactly what to do. First we wash the carrots, onions, and potatoes. Then she lets me cut the \
            soft vegetables while she handles the onions. "Onions make everyone cry," she says, "so I'll \
            save you from that." We put everything into a big pot with water, salt, and a few bay leaves. \
            The soup has to cook slowly for about 2 hours. While we wait, Grandma tells me stories about the \
            farm where she grew up. Sometimes she asks me to taste the soup and decide if it needs more \
            pepper. "You have a good nose for cooking," she told me last week. When the soup is finally \
            ready, the whole family sits down together, and nobody leaves the table hungry.
            """),
            ReadingPassage(title: "A train journey", body: """
            The train left the station at 7 in the morning, just as the sky turned pale. I had a window \
            seat, a sandwich, and a book I never opened. At first we passed rows of houses and back gardens \
            with washing on the lines. Then the city fell away, and green fields rolled past for miles. Cows \
            lifted their heads to watch us go by. An older woman sat across from me with a basket on her \
            knees. "Are you going far?" she asked. "All the way to the coast," I said. She smiled and told \
            me she made the same trip every year to visit her sister. We talked about our families and the \
            places we wanted to see. By the time the sea appeared, shining between two hills, it felt as if \
            we had known each other for years.
            """),
        ],
        // Level 5
        [
            ReadingPassage(title: "A visit to the museum", body: """
            The natural history museum in our town is housed in an old stone building with tall columns and \
            a heavy wooden door. Inside, the air is cool and smells faintly of polish. The main hall is \
            dominated by a huge skeleton (a dinosaur, of course) whose head nearly touches the ceiling. \
            Children gather beneath it, pointing at the long tail and the sharp teeth. Beyond the hall, the \
            rooms grow quieter. One gallery is filled with glass cases of minerals: purple amethyst, \
            glittering pyrite, and pale crystals of quartz. Another holds butterflies pinned in careful \
            rows, their wings still bright after many decades. My favorite room, however, is the one with \
            the old globes and navigation tools; I could spend hours studying them. A guide once told me \
            that every object here has two stories - the story of what it is, and the story of how it \
            arrived. That idea has stayed with me ever since, and now I never look at a display case in \
            quite the same way.
            """),
            ReadingPassage(title: "A mountain walk", body: """
            We set off from the village just after dawn, our boots crunching on frost-covered grass. The \
            path climbed gently at first, winding through pine woods where the only sounds were birdsong and \
            the creak of branches. After an hour, the trees thinned out and the real climb began. The trail \
            became steep and rocky; we had to stop often to catch our breath. Above us, the summit was \
            hidden in a thin layer of cloud. Mountain weather can change quickly, so we had packed extra \
            layers: a warm hat, gloves, and a waterproof jacket each. Halfway up, a cold wind arrived out of \
            nowhere, and the first drops of rain stung our faces. Should we turn back? We decided to wait it \
            out behind a large boulder. Ten minutes later (it felt much longer), the cloud broke apart and \
            sunlight poured across the valley below. The view was breathtaking! Lakes gleamed like scattered \
            coins, and the village looked small enough to hold in one hand.
            """),
            ReadingPassage(title: "The life of a river", body: """
            Every river begins somewhere small. It might be a spring bubbling out of a hillside, a melting \
            glacier, or simply rain gathering in a high meadow. At first the water is a narrow stream, quick \
            and noisy as it tumbles over stones. As other streams join it, the river grows wider and \
            stronger. In the hills it carves deep valleys; over thousands of years, flowing water can wear \
            away solid rock. Lower down, the land flattens and the river slows. It begins to wander in wide \
            loops called meanders, dropping the sand and mud it has carried from the mountains. This rich \
            soil is one reason why so many towns and farms have grown up along riverbanks. Rivers have also \
            served as roads: long before railways, boats carried people, timber, and grain along them. \
            Finally, the slow-moving river reaches the sea. Fresh water mixes with salt water, and the long \
            journey from the high ground comes to an end.
            """),
        ],
        // Level 6
        [
            ReadingPassage(title: "The night sky", body: """
            On a clear night far from city lights, the sky reveals a depth that most of us rarely see. At \
            first only the brightest stars appear, scattered like sparks above the horizon. Then, as the \
            eyes adjust to the darkness, hundreds more emerge, and a pale, cloudy band stretches overhead. \
            That band is the Milky Way, the galaxy to which our own Sun belongs, seen edge-on from within. \
            It is humbling to remember that the light reaching us tonight left many of those stars long \
            before anyone now alive was born; in a sense, looking up is a way of looking back in time. For \
            thousands of years, people have studied these patterns with patience and care. Farmers watched \
            them to judge the seasons, and sailors relied on them to find their way across open water. \
            Different cultures grouped the stars into their own figures - hunters, animals, rivers, ladders \
            - and told stories that explained their slow turning. Today we understand far more about what \
            stars are made of and how they live and die, yet knowledge has not dulled the wonder. If \
            anything, it has deepened it. Standing in a cold field at midnight, with the grass damp \
            underfoot and the silence almost total, one can feel both very small and strangely at home.
            """),
            ReadingPassage(title: "The old map", body: """
            In the back of a secondhand shop, wedged between a broken clock and a box of faded postcards, I \
            found an old map folded into a leather case. The paper was soft and brown at the edges, and it \
            opened with a faint crackle, as though reluctant to give up its secrets. It showed a stretch of \
            coastline I did not recognize. The mapmaker had drawn every bay and headland by hand in fine \
            ink, and tiny ships sailed across the empty sea. Inland, the detail faded quickly: a few rivers \
            trailed off into blank space, and one mountain range simply stopped, as if the artist had run \
            out of information, or patience. What struck me most were the notes in the margins. Someone had \
            written in pencil, in a small, careful script, recording depths of water, the names of villages, \
            and once, beside a lonely island, the single word "fresh," which I took to mean drinking water. \
            I bought the map for very little and have spent many evenings since trying to identify the \
            place. I have not succeeded yet. Still, I have come to value the mystery itself. A modern map \
            tells you everything at once; this one invites you to imagine the rest.
            """),
            ReadingPassage(title: "A city at night", body: """
            When the last office lights go out and the evening crowds thin, the city does not sleep so much \
            as change its character. The noise of the day, a constant roar of engines and voices, softens \
            into separate sounds that can be picked out one by one: a delivery truck reversing in an alley, \
            the hiss of a street sweeper, footsteps echoing under a bridge. Shop windows glow with displays \
            meant for no one in particular. Above the rooftops, the sky never becomes fully dark; instead it \
            holds a dull orange haze, the reflected light of countless streetlamps. Yet the city at night is \
            far from empty. Bakers arrive before dawn to fire their ovens. Nurses and cleaners begin their \
            shifts, and taxi drivers circle the quiet avenues in search of late passengers. In the small \
            hours, a corner cafe becomes a meeting place for people whose days run opposite to everyone \
            else's. There is a particular freedom in walking through these streets, when familiar places \
            seem larger and stranger than they do at noon. The river, invisible by day behind traffic and \
            buildings, suddenly makes itself known, carrying broken reflections of the bridges as it slides \
            toward the sea.
            """),
        ],
    ]



}
