library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use IEEE.MATH_REAL.ALL;

entity hann_rom is
    Port (
        clk  : in  STD_LOGIC;
        addr : in  STD_LOGIC_VECTOR (9 downto 0);
        dout : out STD_LOGIC_VECTOR (15 downto 0) 
    );
end hann_rom;

architecture Behavioral of hann_rom is
    type rom_type is array (0 to 1023) of std_logic_vector(15 downto 0);

    function init_hann_rom return rom_type is
        variable tmp : rom_type;
        variable w   : real;
        variable wi  : integer;
    begin
        for n in 0 to 1023 loop
            w  := 0.5 * (1.0 - cos(2.0 * MATH_PI * real(n) / 1024.0));
            wi := integer(round(w * 32767.0));
            if wi > 32767 then wi := 32767; end if;
            if wi < 0 then wi := 0; end if;
            tmp(n) := std_logic_vector(to_unsigned(wi, 16));
        end loop;
        return tmp;
    end function;

    constant HANN_TABLE : rom_type := init_hann_rom;
begin
    process(clk)
    begin
        if rising_edge(clk) then
            dout <= HANN_TABLE(to_integer(unsigned(addr)));
        end if;
    end process;
end Behavioral;
