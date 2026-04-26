library ieee;
use ieee.std_logic_1164.all;
USE ieee.numeric_std.all; 

entity make_image1 is
	port(
		vsync: in std_logic;
		pixel_row:  in integer range 0 to 480; 
		pixel_column: in integer range 0 to 640;
		red, green, blue: out std_logic_vector(7 downto 0);
		button, switch: in std_logic);
	end;
	
architecture image of make_image1 is

	CONSTANT jump_force: integer:= 18;
	CONSTANT gravity: integer:= 1;
	CONSTANT terminal_velocity: integer:= 15;

	SIGNAL all_on: STD_LOGIC_VECTOR(3 downto 0);
	SIGNAL ball_on: STD_LOGIC;
	SIGNAL floor_on: STD_LOGIC;
	SIGNAL obstacle_on: STD_LOGIC;
	SIGNAL progress_on: STD_LOGIC;


	SIGNAL on_ground : STD_LOGIC := '1';

	SIGNAL ball_y_motion: integer range -50 to 50 := 0;
	SIGNAL ball_y_pos: integer range 0 to 480:= 200; 
	SIGNAL ball_x_pos: integer range 0 to 640:= 200; 
	CONSTANT bottom_of_screen: integer := 480;
	CONSTANT top_of_screen: integer := 1;
	CONSTANT right_of_screen: integer := 640;
	CONSTANT left_of_screen: integer:= 1;

	CONSTANT floor_width: integer:= 120;
	CONSTANT size: integer:= 30;

	CONSTANT obstacle_height: integer:= 30;
	CONSTANT obstacle_width: integer:= 100;
	CONSTANT num_obstacles : integer := 3;
	TYPE obstacle_array IS ARRAY (0 TO num_obstacles-1) OF integer;
	SIGNAL obstacle_x_pos : obstacle_array := (640, 900, 1160);
	SIGNAL obstacle_y_pos : obstacle_array := (330, 280, 310);
	SIGNAL obstacle_x_motion: integer range -500 to 500 := 5;

	TYPE state_t is (PLAYING, DEAD, WIN);
	SIGNAL game_state : state_t := PLAYING;

	SIGNAL lfsr : std_logic_vector(15 downto 0) := "1011000110100101";
	SIGNAL obstacle_spawn_offset : integer range 0 to 400 := 0;

	CONSTANT length_multiplier: integer := 6;
	CONSTANT game_length: integer := (560 * length_multiplier);
	SIGNAL progress : integer range 0 to game_length:= 0;
	
	

	CONSTANT progress_height: integer:= 30;
	CONSTANT progress_left: integer:= 40;



BEGIN 

------------------------------------
	check_pixel: PROCESS (ball_x_pos, ball_y_pos, pixel_column, pixel_row)
	BEGIN                                
		IF (pixel_column >= ball_x_pos) AND (pixel_column <= ball_x_pos + size) AND  
		   (pixel_row >= ball_y_pos) AND (pixel_row <= ball_y_pos + size)  
		THEN
			ball_on <= '1';							
		ELSE
			ball_on <= '0';
		END IF;
	END PROCESS;

------------------------------------
	check_floor: PROCESS (pixel_column, pixel_row)
	BEGIN                                
		IF (pixel_row >= (bottom_of_screen - floor_width)) AND (pixel_row <= bottom_of_screen)  
		THEN
			floor_on <= '1';							
		ELSE
			floor_on <= '0';
		END IF;
	END PROCESS;

------------------------------------
	check_obstacle: PROCESS (pixel_column, pixel_row, obstacle_x_pos, obstacle_y_pos)
	BEGIN
		obstacle_on <= '0';
		FOR i IN 0 TO num_obstacles-1 LOOP
			IF (pixel_column >= obstacle_x_pos(i)) AND (pixel_column <= obstacle_x_pos(i) + obstacle_width) AND
			   (pixel_row    >= obstacle_y_pos(i)) AND (pixel_row    <= obstacle_y_pos(i) + obstacle_height) THEN
				obstacle_on <= '1';
			END IF;
		END LOOP;
	END PROCESS;

------------------------------------
	check_progress: PROCESS (pixel_column, pixel_row, progress)
	BEGIN                                
		IF (pixel_row >= (bottom_of_screen - (2*progress_height))) AND 
		   (pixel_row <= bottom_of_screen - progress_height) AND 
		   (pixel_column >= progress_left) AND 
		   (pixel_column <= (progress_left + (progress/length_multiplier)))  
		THEN
			progress_on <= '1';							
		ELSE
			progress_on <= '0';
		END IF;
	END PROCESS;

--------------------------------
	all_on <= ball_on & floor_on & obstacle_on & progress_on;

--------------------------------
	setcolor: PROCESS (all_on, game_state)
	BEGIN
		IF game_state = DEAD THEN
			red <= (OTHERS => '1'); 
			green <= (OTHERS => '0'); 
			blue <= (OTHERS => '0');
		ELSIF game_state = WIN THEN
			red <= (OTHERS => '0'); 
			green <= (OTHERS => '0'); 
			blue <= (OTHERS => '1');
		ELSE
			CASE all_on IS
				WHEN "1000" => -- player
					IF switch = '1' THEN
						red <= (OTHERS => '1'); 
						green <= (OTHERS => '0'); 
						blue <= (OTHERS => '0');
					ELSE
						red <= (OTHERS => '0'); 
						green <= (OTHERS => '0'); 
						blue <= (OTHERS => '1');
					END IF;
				WHEN "0100" => -- floor
					red <= (OTHERS => '0'); 
					green <= (OTHERS => '1'); 
					blue <= (OTHERS => '1');
				WHEN "0010" => -- obstacle
					red <= (OTHERS => '1'); 
					green <= (OTHERS => '1'); 
					blue <= (OTHERS => '1');
				WHEN "0001" => -- progress
					red <= (OTHERS => '0'); 
					green <= (OTHERS => '1'); 
					blue <= (OTHERS => '0');
				WHEN OTHERS => -- background
					red <= (OTHERS => '0'); 
					green <= (OTHERS => '0'); 
					blue <= (OTHERS => '0');
			END CASE;
		END IF;
	END PROCESS;

------------------------------------	
	y_motion: PROCESS
		VARIABLE v_motion   : integer range -50 to 50;
		VARIABLE v_on_ground: std_logic;
	BEGIN				
		WAIT UNTIL (vsync'event AND vsync = '1');	

		IF (game_state /= PLAYING) THEN
			progress <= 0;
			IF button = '0' THEN
				ball_y_pos    <= bottom_of_screen - floor_width - size;
				ball_y_motion <= 0;
				on_ground     <= '1';
				game_state    <= PLAYING;
			END IF;

		ELSIF game_state = PLAYING THEN
			progress <= progress + 1;
			IF switch = '1' THEN -- hard mode
				obstacle_x_motion <= 5 + (5*(progress/(length_multiplier*100)));
			ELSE -- easy mode
				obstacle_x_motion <= 5;
			END IF;
			IF (progress >= game_length) THEN
				game_state <= WIN;
			END IF;

			v_motion    := ball_y_motion;
			v_on_ground := on_ground;

			-- Jump logic
			IF (button = '0') AND (v_on_ground = '1') THEN
				v_motion    := -jump_force;
				v_on_ground := '0';	
			END IF;
        
			-- Apply gravity only when airborne
			IF (v_on_ground = '0') THEN
				IF (v_motion + gravity > terminal_velocity) THEN 
					v_motion := terminal_velocity;
				ELSE
					v_motion := v_motion + gravity;
				END IF;
			END IF;

			-- Assume airborne until a surface collision proves otherwise
			v_on_ground := '0';
        
			-- Bump head on underside of obstacle
			FOR i IN 0 TO num_obstacles-1 LOOP
				IF (obstacle_x_pos(i)                  <= ball_x_pos + size) AND
				   (obstacle_x_pos(i) + obstacle_width >= ball_x_pos) AND
				   (ball_y_pos                          >= obstacle_y_pos(i) + obstacle_height) AND
				   (ball_y_pos + v_motion               <= obstacle_y_pos(i) + obstacle_height) THEN
					ball_y_pos    <= obstacle_y_pos(i) + obstacle_height;
					ball_y_motion <= 0;
					v_motion      := 0;
				END IF;
			END LOOP;

			-- Land on floor
			IF (ball_y_pos + v_motion) >= (bottom_of_screen - floor_width - size) THEN
				ball_y_pos    <= bottom_of_screen - floor_width - size;
				ball_y_motion <= 0;
				v_motion      := 0;
				v_on_ground   := '1';
			ELSE
				ball_y_pos    <= ball_y_pos + v_motion;
				ball_y_motion <= v_motion;
			END IF;

			-- Land on top of obstacle
			FOR i IN 0 TO num_obstacles-1 LOOP
				IF (obstacle_x_pos(i)                  <= ball_x_pos + size) AND
				   (obstacle_x_pos(i) + obstacle_width >= ball_x_pos) AND
				   (ball_y_pos + size                  <= obstacle_y_pos(i)) AND
				   (ball_y_pos + v_motion + size        >= obstacle_y_pos(i)) THEN
					ball_y_pos    <= obstacle_y_pos(i) - size;
					ball_y_motion <= 0;
					v_motion      := 0;
					v_on_ground   := '1';
				END IF;
			END LOOP;

			-- Side collision
			FOR i IN 0 TO num_obstacles-1 LOOP
				IF (obstacle_x_pos(i)     <= ball_x_pos + size) AND
				   (obstacle_x_pos(i)     >= ball_x_pos) AND
				   (ball_y_pos + size     >= obstacle_y_pos(i) + 5) AND
				   (ball_y_pos            <= obstacle_y_pos(i) + obstacle_height - 5) THEN
					game_state <= DEAD;
				END IF;
			END LOOP;

			on_ground <= v_on_ground;
		END IF;

	END PROCESS;

------------------------------------	
	obstacle_motion: PROCESS
	BEGIN				
		WAIT UNTIL (vsync'event AND vsync = '1');

		IF (game_state /= PLAYING) THEN
			IF button = '0' THEN
				obstacle_x_pos <= (640, 900, 1160);
				obstacle_y_pos <= (330, 280, 310);
			END IF;
		ELSIF game_state = PLAYING THEN
			FOR i IN 0 TO num_obstacles-1 LOOP
				IF obstacle_x_pos(i) < -obstacle_width THEN
					obstacle_x_pos(i) <= 640 + obstacle_spawn_offset;
					obstacle_y_pos(i) <= 200 + to_integer(unsigned(lfsr(6 downto 0)));
				ELSE
					obstacle_x_pos(i) <= obstacle_x_pos(i) - obstacle_x_motion;
				END IF;
			END LOOP;
		END IF;
	END PROCESS;

-----------------------------------
	lfsr_proc: PROCESS
	BEGIN
		WAIT UNTIL (vsync'event AND vsync = '1');
		lfsr <= lfsr(14 downto 0) & (lfsr(15) XOR lfsr(13) XOR lfsr(12) XOR lfsr(10));
		obstacle_spawn_offset <= to_integer(unsigned(lfsr(8 downto 0)));
	END PROCESS;

END;