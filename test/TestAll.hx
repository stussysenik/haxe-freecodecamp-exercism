class TestAll {
	static function main() {
		utest.UTest.run([new ScaffoldTest(), new ChromaTest(), new CanonicalTest(), new ContentHashTest(), new EventLogTest(), new SrsTest(), new StatsTest(), new CourseSchemaTest(), new GenerationTest(), new PipelineTest(), new LibraryTest(), new RouteTest(), new StoreTest(), new SessionTest(), new BundleTest(), new ShellTest()]);
	}
}
