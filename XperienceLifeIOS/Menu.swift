//
//  Menu.swift
//  XperienceLifeIOS
//
//  Created by Logan O'Roark on 10/22/25.
//

import SwiftUI

struct Menu: View {
    var body: some View {
        NavigationView {
            VStack{
                NavigationLink(destination: TrackerMenu()){
                    Text("Tracker")
                }
                NavigationLink(destination: GoalMenu()){
                    Text("Goal")
                }
                NavigationLink(destination: StatMenu()){
                    Text("Stats")
                }
                Button("Customize Player"){
                    
                }
                Button("Item Select"){
                    
                }
            }
            
        }
        .navigationBarBackButtonHidden(true)
    }
}

#Preview{
    Menu()
}
