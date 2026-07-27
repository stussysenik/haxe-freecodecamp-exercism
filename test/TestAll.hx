class TestAll {
	static function main() {
		utest.UTest.run([new ScaffoldTest(), new ChromaTest()]);
	}
}
