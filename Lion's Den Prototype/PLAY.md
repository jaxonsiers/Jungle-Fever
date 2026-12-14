# Jungle Fever · Lion's Den

Play in a desktop browser with a keyboard. Press M to return to the lodge. Click Rival before selecting an arena mode to switch between a friend on this keyboard and a CPU opponent.

| Player | Move | Roar | Dash |
| --- | --- | --- | --- |
| P1 · Mint | WASD | F | G |
| P2 · Gold | Arrow keys | K | L |

Apex Trials gives both players the same animal powers. Lion is balanced, Cheetah is quick and Gorilla has the longest reach. Each roar hits in a circle. Time a dash to evade. Take all five hearts or lead on health after 45 seconds. Ties replay for no points.

The Hunt is a local rescue race. Get close to the cub, then guide it to your home ring. Roar near the other guardian to break their lead. First to three rounds wins either mode. Enter plays a rematch. Local win counts are separate for CPU and two-player matches.

## Solo

Move with WASD, sprint with Shift, jump with Space and slide with C while moving. Click to capture the mouse, press E to interact, use click or F for vines and Q for Lion Roar in a fight. Escape releases the mouse.

Story starts at feeding time. After backup, find the torn order by the pass. The clue points to a future chapter. Continue resumes at the last cleared round with recovered parts, armor and clue progress on this browser. Starting over replaces this save after confirmation. Enter starts the next wave.

Den Defense skips straight to the siege. Boss Rush times the three boss waves including their escorts, with the same gear each run. Only active battle time counts, including retries. These runs do not overwrite Story.

## Development

Open project.godot in Godot 4.7.2. To test on macOS with the editor executable on PATH, run `HOME=$(mktemp -d) godot --headless -s smoke.gd --quit-after 500` in this directory. Check for six PASS lines and no script errors. The temporary home isolates test saves.

Serve the repository's public directory over HTTP for browser play. When rebuilding with the same engine, use the Web preset to export the pack to ../public/index.pck and update its byte count in ../public/index.html.
